// قاعدة البيانات: SQLite المدمجة في Node نفسه (node:sqlite) —
// ملف واحد على القرص، من غير سيرفر قاعدة بيانات ومن غير مكتبات.
import { mkdirSync } from 'node:fs';
import { dirname, isAbsolute, join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';

import { backendRoot } from './env.js';

export function resolveDbPath(dbPath) {
  const raw = dbPath ?? process.env.DB_PATH;
  if (!raw) return join(backendRoot, 'data', 'selsela.db');
  return isAbsolute(raw) ? raw : join(backendRoot, raw);
}

export function openDb(dbPath) {
  const path = resolveDbPath(dbPath);
  if (path !== ':memory:') mkdirSync(dirname(path), { recursive: true });
  const db = new DatabaseSync(path);
  db.exec('PRAGMA journal_mode = WAL;');
  db.exec('PRAGMA foreign_keys = ON;');
  db.exec(`
    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      email TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      created_at TEXT NOT NULL
    );

    -- المفتاح المركّب (user_id, id) بيضمن إن عادات كل مستخدم
    -- منفصلة تمامًا حتى لو تشابهت معرفات العادات بين مستخدمين.
    CREATE TABLE IF NOT EXISTS habits (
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
    );

    -- كل يوم متسجل صف لوحده، والمفتاح المركّب بيمنع تكرار نفس اليوم.
    CREATE TABLE IF NOT EXISTS checkins (
      user_id TEXT NOT NULL,
      habit_id TEXT NOT NULL,
      day TEXT NOT NULL,
      PRIMARY KEY (user_id, habit_id, day),
      FOREIGN KEY (user_id, habit_id)
        REFERENCES habits(user_id, id) ON DELETE CASCADE
    );
  `);
  // ترحيل آمن لقواعد بيانات موجودة من قبل الأهداف المرنة:
  // إضافة العمود بقيمة افتراضية ٧ (يومي) من غير لمس أي بيانات.
  const columns = db.prepare('PRAGMA table_info(habits)').all();
  if (!columns.some((c) => c.name === 'weekly_goal')) {
    db.exec(
      'ALTER TABLE habits ADD COLUMN weekly_goal INTEGER NOT NULL DEFAULT 7',
    );
  }
  return db;
}

// تحويل صف عادة + أيامها لشكل JSON اللي التطبيق بيتوقعه.
export function habitRowToJson(db, row) {
  const days = db
    .prepare(
      'SELECT day FROM checkins WHERE user_id = ? AND habit_id = ? ORDER BY day',
    )
    .all(row.user_id, row.id)
    .map((r) => r.day);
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

export function listUserHabits(db, userId) {
  const rows = db
    .prepare(
      'SELECT * FROM habits WHERE user_id = ? AND deleted = 0 ORDER BY created_at, id',
    )
    .all(userId);
  return rows.map((row) => habitRowToJson(db, row));
}
