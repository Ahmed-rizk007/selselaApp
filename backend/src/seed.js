// بيانات عرض جاهزة للمناقشة: حساب تجريبي بـ٤ عادات وتاريخ ٢١ يوم،
// بأنماط مختلفة عشان درجات خطر كسر السلسلة تطلع مختلفة بين العادات.
// التشغيل المتكرر آمن: بيصفّر بيانات الحساب التجريبي ويعيد بناءها.
import { pathToFileURL } from 'node:url';

import { hashPassword } from './auth.js';
import { openDb } from './db.js';
import { loadEnv } from './env.js';
import { addDays, dayKey } from './risk.js';

export const DEMO_EMAIL = 'demo@selsela.app';
export const DEMO_PASSWORD = 'Demo1234';

// الأنماط مكتوبة كأيام فائتة من آخر ٢١ يوم (٠ = النهاردة).
const DEMO_HABITS = [
  {
    id: 'demo-reading',
    name: 'قراءة ٣٠ صفحة',
    iconIndex: 1, // menu_book في HabitCatalog
    colorValue: 4280191144, // 0xFF1E88A8
    missedOffsets: [17, 9], // منتظمة جدًا ومسجلة النهاردة ← خطر منخفض
  },
  {
    id: 'demo-water',
    name: 'ماء ٢ لتر',
    iconIndex: 0, // water_drop في HabitCatalog
    colorValue: 4281245291, // 0xFF2E9E6B
    missedOffsets: [0, 1, 6, 7, 13, 14, 20], // بتقع قريب ← خطر متوسط/عالي
  },
  {
    id: 'demo-exercise',
    name: 'تمرين ٢٠ دقيقة',
    iconIndex: 2,
    colorValue: 4292903226, // 0xFFE0813A
    missedOffsets: [0, 1, 2, 3, 5, 7, 9, 11, 14, 16, 18, 20], // متقطعة ← خطر عالي
  },
  {
    id: 'demo-meditation',
    name: 'تأمل ١٠ دقايق',
    iconIndex: 3,
    colorValue: 4286274774, // 0xFF7B5CD6
    missedOffsets: [0, 8, 16], // كويسة بس لسه مسجلتش النهاردة ← خطر منخفض/متوسط
  },
];

export async function seed(db, today = new Date()) {
  await db.ready;
  const now = new Date().toISOString();
  const existing = await db.get('SELECT * FROM users WHERE email = ?', DEMO_EMAIL);
  const user = existing ?? {
    id: 'u-demo',
    name: 'مستخدم العرض',
    email: DEMO_EMAIL,
    created_at: now,
  };

  // كل الكتابة في معاملة واحدة ذرّية على المصدرين (محلي أو Turso):
  // يا حساب العرض يتبني كامل، يا ميحصلش أي تغيير.
  const statements = [
    existing
      ? {
          // نضمن إن باسورد العرض ثابت مهما اتغيرت البيانات.
          sql: 'UPDATE users SET password_hash = ? WHERE id = ?',
          args: [hashPassword(DEMO_PASSWORD), user.id],
        }
      : {
          sql: 'INSERT INTO users (id, name, email, password_hash, created_at) VALUES (?, ?, ?, ?, ?)',
          args: [user.id, user.name, DEMO_EMAIL, hashPassword(DEMO_PASSWORD), now],
        },
    { sql: 'DELETE FROM checkins WHERE user_id = ?', args: [user.id] },
    { sql: 'DELETE FROM habits WHERE user_id = ?', args: [user.id] },
  ];

  const createdAt = addDays(today, -21).toISOString();
  for (const habit of DEMO_HABITS) {
    statements.push({
      sql: `INSERT INTO habits (id, user_id, name, icon_index, color_value, created_at, updated_at, deleted, weekly_goal)
            VALUES (?, ?, ?, ?, ?, ?, ?, 0, 7)`,
      args: [
        habit.id,
        user.id,
        habit.name,
        habit.iconIndex,
        habit.colorValue,
        createdAt,
        now,
      ],
    });
    for (let offset = 0; offset <= 20; offset += 1) {
      if (habit.missedOffsets.includes(offset)) continue;
      statements.push({
        sql: 'INSERT OR IGNORE INTO checkins (user_id, habit_id, day) VALUES (?, ?, ?)',
        args: [user.id, habit.id, dayKey(addDays(today, -offset))],
      });
    }
  }
  await db.transaction(statements);
  return user;
}

const isMain = process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isMain) {
  loadEnv();
  let db;
  try {
    // لو متغيرات Turso مضبوطة، الـ seed بيروح لقاعدة البيانات
    // الأونلاين؛ لو مش مضبوطة، بيشتغل محلي زي ما هو بالظبط.
    db = openDb();
    await db.ready;
    await seed(db);
  } catch (error) {
    console.error(`الـ seed فشل: ${error.message}`);
    process.exit(1);
  }
  console.log(
    db.kind === 'turso'
      ? 'بيانات العرض جاهزة على Turso (أونلاين).'
      : 'بيانات العرض جاهزة محليًا.',
  );
  await db.close();
  console.log(`الإيميل: ${DEMO_EMAIL}`);
  console.log(`الباسورد: ${DEMO_PASSWORD}`);
}
