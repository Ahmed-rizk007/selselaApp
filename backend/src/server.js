// سيرفر سِلسلة: HTTP API من مكتبة node:http المدمجة فقط.
// الطبقات: مصادقة JWT ← تحقق من الملكية ← قاعدة بيانات (SQLite محلية
// افتراضيًا، أو Turso أونلاين لو متغيراتها مضبوطة — شوف src/db.js)،
// وفوقها طبقة ذكاء (خطر كسر السلسلة + المدرب الذكي).
import { createServer as createHttpServer } from 'node:http';
import { networkInterfaces } from 'node:os';
import { pathToFileURL } from 'node:url';

import { hashPassword, signToken, verifyPassword, verifyToken } from './auth.js';
import { coachReply } from './coach.js';
import { listUserHabits, openDb } from './db.js';
import { loadEnv } from './env.js';
import {
  allRisks,
  dayKey,
  isValidDayKey,
  normalizeWeeklyGoal,
  parseDayKey,
} from './risk.js';

loadEnv();

const MAX_BODY_BYTES = 1024 * 1024; // حد أقصى ١ ميجا لجسم الطلب
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function sendJson(res, status, body) {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  });
  res.end(payload);
}

function sendError(res, status, message) {
  sendJson(res, status, { error: message });
}

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (chunk) => {
      size += chunk.length;
      if (size > MAX_BODY_BYTES) {
        reject(new HttpError(413, 'حجم الطلب كبير زيادة عن اللزوم.'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8').trim();
      if (!raw) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new HttpError(400, 'جسم الطلب مش JSON سليم.'));
      }
    });
    req.on('error', () => reject(new HttpError(400, 'حصلت مشكلة في قراءة الطلب.')));
  });
}

// التحقق من التوكن: كل endpoint محمي بيعدي من هنا الأول،
// ومعرف المستخدم بييجي من التوكن نفسه مش من جسم الطلب،
// فمحدش يقدر يطلب بيانات مستخدم تاني.
async function requireUser(req, db) {
  const header = req.headers.authorization ?? '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) {
    throw new HttpError(401, 'لازم تسجّل دخول الأول.');
  }
  const claims = verifyToken(token);
  if (!claims) throw new HttpError(401, 'جلستك انتهت، سجّل دخول من جديد.');
  const user = await db.get(
    'SELECT id, name, email FROM users WHERE id = ?',
    claims.sub,
  );
  if (!user) throw new HttpError(401, 'الحساب ده مش موجود.');
  return user;
}

function publicUser(user) {
  return { id: user.id, name: user.name, email: user.email };
}

function validateCredentials(body, { requireName }) {
  const name = typeof body?.name === 'string' ? body.name.trim() : '';
  const email = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
  const password = typeof body?.password === 'string' ? body.password : '';
  if (requireName && name.length < 2) {
    throw new HttpError(400, 'الاسم لازم يكون حرفين على الأقل.');
  }
  if (!EMAIL_RE.test(email)) throw new HttpError(400, 'اكتب إيميل صحيح.');
  // شرط طول الباسورد عند إنشاء الحساب بس؛ عند الدخول أي باسورد غلط
  // لازم يرجع نفس رسالة «الإيميل أو الباسورد غلط» من غير تفاصيل.
  if (requireName && password.length < 6) {
    throw new HttpError(400, 'الباسورد لازم يكون ٦ حروف أو أرقام على الأقل.');
  }
  if (!password) throw new HttpError(400, 'اكتب الباسورد.');
  return { name, email, password };
}

function validateHabit(raw) {
  if (!raw || typeof raw !== 'object') {
    throw new HttpError(400, 'بيانات عادة غير سليمة.');
  }
  const id = typeof raw.id === 'string' ? raw.id.trim() : '';
  const name = typeof raw.name === 'string' ? raw.name.trim() : '';
  if (!id) throw new HttpError(400, 'كل عادة لازم يكون ليها معرف.');
  if (!name && raw.deleted !== true) throw new HttpError(400, 'اسم العادة مطلوب.');

  const createdAt = raw.createdAt ? new Date(raw.createdAt) : new Date();
  const updatedAt = raw.updatedAt ? new Date(raw.updatedAt) : createdAt;
  if (Number.isNaN(createdAt.getTime()) || Number.isNaN(updatedAt.getTime())) {
    throw new HttpError(400, 'تواريخ العادة غير سليمة.');
  }

  const doneDays = Array.isArray(raw.doneDays) ? raw.doneDays : [];
  for (const day of doneDays) {
    if (!isValidDayKey(day)) throw new HttpError(400, `يوم تسجيل غير سليم: ${day}`);
  }

  return {
    id,
    name,
    iconIndex: Number.isFinite(raw.iconIndex) ? Math.trunc(raw.iconIndex) : 0,
    colorValue: Number.isFinite(raw.colorValue) ? Math.trunc(raw.colorValue) : 4281245291,
    createdAt: createdAt.toISOString(),
    updatedAt: updatedAt.toISOString(),
    doneDays: [...new Set(doneDays)].sort(),
    deleted: raw.deleted === true,
    weeklyGoal: normalizeWeeklyGoal(raw.weeklyGoal),
  };
}

// المزامنة: بنقارن updatedAt، والأحدث يكسب.
// كده التطبيق يقدر يشتغل أوفلاين ويرفع تغييراته لما النت يرجع،
// والحذف بيتنقل كعلامة deleted بدل ما العادة ترجع تظهر من جهاز تاني.
async function syncHabits(db, userId, incoming) {
  // بنقرأ النسخ الحالية الأول عشان نقرر مين يكسب، وبعدين بنكتب
  // كل التغييرات في معاملة واحدة ذرّية على المصدرين (محلي أو Turso).
  const existingRows = await db.all(
    'SELECT id, updated_at FROM habits WHERE user_id = ?',
    userId,
  );
  const existingById = new Map(existingRows.map((row) => [row.id, row.updated_at]));

  const statements = [];
  for (const habit of incoming) {
    const existingUpdatedAt = existingById.get(habit.id);
    if (
      existingUpdatedAt &&
      new Date(existingUpdatedAt) >= new Date(habit.updatedAt)
    ) {
      continue; // نسخة السيرفر أحدث أو مساوية، منلمسهاش
    }
    // لو نفس العادة اتكررت في نفس الطلب، المقارنة الجاية تبقى
    // ضد النسخة اللي لسه قابلينها — زي السلوك القديم بالظبط.
    existingById.set(habit.id, habit.updatedAt);
    statements.push(
      {
        sql: `INSERT INTO habits (id, user_id, name, icon_index, color_value, created_at, updated_at, deleted, weekly_goal)
              VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
              ON CONFLICT(user_id, id) DO UPDATE SET
                name = excluded.name,
                icon_index = excluded.icon_index,
                color_value = excluded.color_value,
                created_at = excluded.created_at,
                updated_at = excluded.updated_at,
                deleted = excluded.deleted,
                weekly_goal = excluded.weekly_goal`,
        args: [
          habit.id,
          userId,
          habit.name,
          habit.iconIndex,
          habit.colorValue,
          habit.createdAt,
          habit.updatedAt,
          habit.deleted ? 1 : 0,
          habit.weeklyGoal,
        ],
      },
      {
        sql: 'DELETE FROM checkins WHERE user_id = ? AND habit_id = ?',
        args: [userId, habit.id],
      },
      ...habit.doneDays.map((day) => ({
        sql: 'INSERT OR IGNORE INTO checkins (user_id, habit_id, day) VALUES (?, ?, ?)',
        args: [userId, habit.id, day],
      })),
    );
  }
  await db.transaction(statements);
}

export function createServer(options = {}) {
  const db = openDb(options);
  // تجزئة وهمية عشان زمن رد «إيميل مش موجود» يبقى زي «باسورد غلط».
  const dummyHash = hashPassword('not-a-real-password');

  const server = createHttpServer(async (req, res) => {
    try {
      const url = new URL(req.url, 'http://localhost');
      const path = url.pathname.replace(/\/+$/, '') || '/';
      const method = req.method;

      if (method === 'OPTIONS') return sendJson(res, 204, {});

      if (method === 'GET' && path === '/health') {
        // الصحة معناها قاعدة البيانات جاهزة فعلًا (المخطط اتعمل)،
        // مش بس إن العملية عايشة — عشان Render ميحوّلش ترافيك بدري.
        try {
          await db.ready;
        } catch {
          return sendJson(res, 503, {
            ok: false,
            service: 'selsela-backend',
            database: db.kind,
            error: 'قاعدة البيانات مش جاهزة.',
            time: new Date().toISOString(),
          });
        }
        return sendJson(res, 200, {
          ok: true,
          service: 'selsela-backend',
          database: db.kind,
          time: new Date().toISOString(),
        });
      }

      // مفيش أي طلب بيخدم قبل ما المخطط يجهز على المصدرين.
      await db.ready;

      if (method === 'POST' && path === '/auth/register') {
        const { name, email, password } = validateCredentials(await readBody(req), {
          requireName: true,
        });
        const existing = await db.get('SELECT id FROM users WHERE email = ?', email);
        if (existing) throw new HttpError(409, 'الإيميل ده مسجل قبل كده، سجّل دخول.');
        const user = {
          id: `u${Date.now()}${Math.random().toString(36).slice(2, 8)}`,
          name,
          email,
        };
        await db.run(
          'INSERT INTO users (id, name, email, password_hash, created_at) VALUES (?, ?, ?, ?, ?)',
          user.id,
          name,
          email,
          hashPassword(password),
          new Date().toISOString(),
        );
        return sendJson(res, 201, { token: signToken(user), user });
      }

      if (method === 'POST' && path === '/auth/login') {
        const { email, password } = validateCredentials(await readBody(req), {
          requireName: false,
        });
        const row = await db.get('SELECT * FROM users WHERE email = ?', email);
        const passwordOk = verifyPassword(password, row?.password_hash ?? dummyHash);
        if (!row || !passwordOk) {
          throw new HttpError(401, 'الإيميل أو الباسورد غلط.');
        }
        const user = publicUser(row);
        return sendJson(res, 200, { token: signToken(user), user });
      }

      // كل اللي جاي محتاج تسجيل دخول.
      const protectedPaths = ['/auth/me', '/auth/logout', '/habits', '/sync', '/ai/risk', '/ai/coach'];
      if (!protectedPaths.includes(path)) {
        throw new HttpError(404, 'المسار ده مش موجود.');
      }
      const user = await requireUser(req, db);

      if (method === 'GET' && path === '/auth/me') {
        return sendJson(res, 200, { user: publicUser(user) });
      }

      if (method === 'POST' && path === '/auth/logout') {
        await readBody(req);
        // التوكن عديم الحالة: الخروج معناه التطبيق يمسح التوكن من عنده.
        return sendJson(res, 200, { ok: true });
      }

      if (method === 'GET' && path === '/habits') {
        return sendJson(res, 200, { habits: await listUserHabits(db, user.id) });
      }

      if (method === 'POST' && path === '/sync') {
        const body = await readBody(req);
        if (!Array.isArray(body?.habits)) {
          throw new HttpError(400, 'ابعت قائمة العادات في حقل habits.');
        }
        await syncHabits(db, user.id, body.habits.map(validateHabit));
        return sendJson(res, 200, { habits: await listUserHabits(db, user.id) });
      }

      // today اختيارية عشان التطبيق يبعت تاريخ جهازه،
      // فحساب «النهاردة» يطابق منطقة المستخدم الزمنية.
      const todayParam = url.searchParams.get('today');
      const today = todayParam && isValidDayKey(todayParam)
        ? parseDayKey(todayParam)
        : parseDayKey(dayKey(new Date()));

      if (method === 'GET' && path === '/ai/risk') {
        const habits = await listUserHabits(db, user.id);
        return sendJson(res, 200, { risks: allRisks(habits, today) });
      }

      if (method === 'POST' && path === '/ai/coach') {
        const body = await readBody(req);
        const message = typeof body?.message === 'string' ? body.message.slice(0, 1000) : '';
        // تاريخ المحادثة: آخر ٦ رسائل بس، بأدوار ونصوص محدودة الطول.
        const history = (Array.isArray(body?.history) ? body.history : [])
          .filter(
            (item) =>
              item &&
              (item.role === 'user' || item.role === 'assistant') &&
              typeof item.text === 'string' &&
              item.text.trim(),
          )
          .slice(-6)
          .map((item) => ({ role: item.role, content: item.text.slice(0, 500) }));
        const habits = await listUserHabits(db, user.id);
        const result = await coachReply(habits, message, today, history);
        return sendJson(res, 200, result);
      }

      throw new HttpError(404, 'المسار ده مش موجود.');
    } catch (error) {
      if (error instanceof HttpError) return sendError(res, error.status, error.message);
      console.error('خطأ غير متوقع:', error);
      return sendError(res, 500, 'حصلت مشكلة في السيرفر، جرّب تاني.');
    }
  });

  server.db = db;
  return server;
}

function lanAddresses() {
  return Object.values(networkInterfaces())
    .flat()
    .filter((iface) => iface && iface.family === 'IPv4' && !iface.internal)
    .map((iface) => iface.address);
}

const isMain = process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isMain) {
  const port = Number(process.env.PORT) || 3000;
  let server;
  try {
    server = createServer();
    // منسمعش على البورت قبل ما قاعدة البيانات تجهز؛ لو Turso
    // مش واصلة أو الإعدادات ناقصة، نقع بصوت عالي بدل خدمة مكسورة.
    await server.db.ready;
  } catch (error) {
    console.error(`مش قادر أشغّل السيرفر: ${error.message}`);
    process.exit(1);
  }
  server.listen(port, '0.0.0.0', () => {
    console.log(`سيرفر سِلسلة شغال على http://localhost:${port}`);
    console.log(
      server.db.kind === 'turso'
        ? 'قاعدة البيانات: Turso (أونلاين، البيانات محفوظة بره السيرفر).'
        : 'قاعدة البيانات: ملف SQLite محلي.',
    );
    for (const address of lanAddresses()) {
      console.log(`من الموبايل على نفس شبكة الواي فاي: http://${address}:${port}`);
    }
    console.log('جرّب: GET /health — وحساب العرض: npm run seed');
    console.log(
      process.env.AI_API_KEY
        ? `المدرب الذكي: المزود الأساسي مفعّل${process.env.AI2_API_KEY ? ' + مزود احتياطي (AI2) لو الأساسي فشل' : ''}.`
        : process.env.AI2_API_KEY
          ? 'المدرب الذكي: المزود الاحتياطي (AI2) مفعّل لوحده.'
          : 'المدرب الذكي: مفيش AI_API_KEY في .env — الردود هتيجي من المحرك المحلي.',
    );
  });
}
