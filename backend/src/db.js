// قاعدة البيانات بواجهة واحدة غير متزامنة (async) فوق مصدرين:
// - محلي (الافتراضي): SQLite المدمجة في Node (node:sqlite)، ملف واحد
//   على القرص — ده سلوك العرض على اللاب والتابلت زي ما هو بالظبط.
// - Turso (أونلاين): لو TURSO_DATABASE_URL وTURSO_AUTH_TOKEN مضبوطين
//   الاتنين، بنكلم Turso عبر HTTP الرسمي (src/turso.js) من غير مكتبات،
//   فالبيانات تعيش بره السيرفر ومتضيعش مع كل نشر على Render.
// واحد بس من المتغيرين مضبوط = خطأ واضح وقت الفتح، مش سقوط صامت للمحلي.
import { mkdirSync } from 'node:fs';
import { dirname, isAbsolute, join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';

import { backendRoot } from './env.js';
import { createTursoClient, decodeRows, tursoConfigFromEnv } from './turso.js';

export function resolveDbPath(dbPath) {
  const raw = dbPath ?? process.env.DB_PATH;
  if (!raw) return join(backendRoot, 'data', 'selsela.db');
  return isAbsolute(raw) ? raw : join(backendRoot, raw);
}

// الجداول: نفس المخطط بالظبط على المصدرين. كل جملة لوحدها لأن
// Turso عبر HTTP بيرفض كذا جملة في execute واحدة.
const SCHEMA_STATEMENTS = [
  `CREATE TABLE IF NOT EXISTS users (
     id TEXT PRIMARY KEY,
     name TEXT NOT NULL,
     email TEXT NOT NULL UNIQUE,
     password_hash TEXT NOT NULL,
     created_at TEXT NOT NULL
   )`,
  // المفتاح المركّب (user_id, id) بيضمن إن عادات كل مستخدم
  // منفصلة تمامًا حتى لو تشابهت معرفات العادات بين مستخدمين.
  `CREATE TABLE IF NOT EXISTS habits (
     id TEXT NOT NULL,
     user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
     name TEXT NOT NULL,
     icon_index INTEGER NOT NULL DEFAULT 0,
     color_value INTEGER NOT NULL DEFAULT 4281245291,
     created_at TEXT NOT NULL,
     updated_at TEXT NOT NULL,
     deleted INTEGER NOT NULL DEFAULT 0,
     weekly_goal INTEGER NOT NULL DEFAULT 7,
     PRIMARY KEY (user_id, id)
   )`,
  // كل يوم متسجل صف لوحده، والمفتاح المركّب بيمنع تكرار نفس اليوم.
  `CREATE TABLE IF NOT EXISTS checkins (
     user_id TEXT NOT NULL,
     habit_id TEXT NOT NULL,
     day TEXT NOT NULL,
     PRIMARY KEY (user_id, habit_id, day),
     FOREIGN KEY (user_id, habit_id)
       REFERENCES habits(user_id, id) ON DELETE CASCADE
   )`,
];

class LocalDb {
  constructor(path) {
    this.kind = 'local';
    if (path !== ':memory:') mkdirSync(dirname(path), { recursive: true });
    this.raw = new DatabaseSync(path);
    this.raw.exec('PRAGMA journal_mode = WAL;');
    this.raw.exec('PRAGMA foreign_keys = ON;');
  }

  async all(sql, ...args) {
    return this.raw.prepare(sql).all(...args);
  }

  async get(sql, ...args) {
    return this.raw.prepare(sql).get(...args);
  }

  async run(sql, ...args) {
    const result = this.raw.prepare(sql).run(...args);
    return { changes: Number(result.changes) };
  }

  async runMany(statements) {
    for (const { sql, args = [] } of statements) {
      this.raw.prepare(sql).run(...args);
    }
  }

  // معاملة محلية: BEGIN/COMMIT وROLLBACK عند أي خطأ.
  async transaction(statements) {
    if (statements.length === 0) return;
    this.raw.exec('BEGIN');
    try {
      for (const { sql, args = [] } of statements) {
        this.raw.prepare(sql).run(...args);
      }
      this.raw.exec('COMMIT');
    } catch (error) {
      this.raw.exec('ROLLBACK');
      throw error;
    }
  }

  async ping() {
    this.raw.prepare('SELECT 1').get();
  }

  async close() {
    this.raw.close();
  }
}

class TursoDb {
  constructor(config, fetchImpl) {
    this.kind = 'turso';
    this.client = createTursoClient({ ...config, fetchImpl });
  }

  async all(sql, ...args) {
    return decodeRows(await this.client.execute(sql, args));
  }

  async get(sql, ...args) {
    const rows = await this.all(sql, ...args);
    return rows[0];
  }

  async run(sql, ...args) {
    const result = await this.client.execute(sql, args);
    return { changes: Number(result?.affected_row_count ?? 0) };
  }

  async runMany(statements) {
    await this.client.executeMany(statements);
  }

  // معاملة Turso: batch واحدة مشروطة في طلب HTTP واحد
  // (BEGIN...COMMIT وROLLBACK عند الخطأ) — شوف src/turso.js.
  async transaction(statements) {
    await this.client.transaction(statements);
  }

  async ping() {
    await this.client.execute('SELECT 1');
  }

  async close() {
    // مفيش اتصال مفتوح: كل طلب pipeline بيقفل نفسه بـ close.
  }
}

// إنشاء الجداول + ترحيل weekly_goal لقواعد أقدم من الأهداف المرنة.
// آمن يتكرر (idempotent) وبيشتغل على المصدرين قبل ما السيرفر يخدم.
async function initSchema(db) {
  await db.runMany(SCHEMA_STATEMENTS.map((sql) => ({ sql })));
  const columns = await db.all('PRAGMA table_info(habits)');
  if (!columns.some((c) => c.name === 'weekly_goal')) {
    await db.run(
      'ALTER TABLE habits ADD COLUMN weekly_goal INTEGER NOT NULL DEFAULT 7',
    );
  }
}

// فتح قاعدة البيانات. options:
// - نص = مسار ملف محلي صريح (للاختبارات) — بيجبر المحلي.
// - كائن { dbPath, env, fetchImpl } للتحكم في المصدر والاختبار.
// بيرجع كائن قاعدة بيانات وجواه db.ready: وعد بيخلص لما المخطط
// يبقى جاهز، ولازم يتستنى قبل خدمة أي طلب (السيرفر بيعمل كده).
export function openDb(options) {
  const opts = typeof options === 'string' ? { dbPath: options } : (options ?? {});
  const env = opts.env ?? process.env;
  // بيترمي هنا لو الإعدادات ناقصة (واحد بس من المتغيرين).
  const tursoConfig = tursoConfigFromEnv(env);

  const db =
    !opts.dbPath && tursoConfig
      ? new TursoDb(tursoConfig, opts.fetchImpl)
      : new LocalDb(resolveDbPath(opts.dbPath));

  db.ready = initSchema(db);
  // من غير unhandled rejection لو محدش استنى الوعد؛ اللي بيستناه
  // (السيرفر و/health) لسه هيشوف الخطأ بنفسه.
  db.ready.catch(() => {});
  return db;
}

// تحويل صف عادة + أيامها لشكل JSON اللي التطبيق بيتوقعه.
export function habitRowToJson(row, days = []) {
  return {
    id: row.id,
    name: row.name,
    iconIndex: row.icon_index,
    colorValue: row.color_value,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    doneDays: days,
    deleted: row.deleted === 1,
    weeklyGoal: row.weekly_goal ?? 7,
  };
}

export async function listUserHabits(db, userId) {
  const rows = await db.all(
    'SELECT * FROM habits WHERE user_id = ? AND deleted = 0 ORDER BY created_at, id',
    userId,
  );
  if (rows.length === 0) return [];
  // كل أيام المستخدم في استعلام واحد بدل استعلام لكل عادة.
  const checkins = await db.all(
    'SELECT habit_id, day FROM checkins WHERE user_id = ? ORDER BY day',
    userId,
  );
  const daysByHabit = new Map();
  for (const { habit_id: habitId, day } of checkins) {
    if (!daysByHabit.has(habitId)) daysByHabit.set(habitId, []);
    daysByHabit.get(habitId).push(day);
  }
  return rows.map((row) => habitRowToJson(row, daysByHabit.get(row.id) ?? []));
}
