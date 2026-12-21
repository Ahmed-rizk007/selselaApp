// اختبارات عميل Turso بـ fetch وهمي (mocked) — مفيش أي اتصال حقيقي
// بـ Turso هنا. آخر اختبار بيشغّل السيرفر كله فوق Turso وهمية بتنفذ
// الـ pipeline على SQLite في الذاكرة، عشان نتأكد إن الشكل والمسارات
// شغالين من غير ما ندّعي تحقق حي على Turso الحقيقية.
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';

process.env.JWT_SECRET = 'test-secret';
delete process.env.AI_API_KEY;
delete process.env.AI2_API_KEY;
delete process.env.TURSO_DATABASE_URL;
delete process.env.TURSO_AUTH_TOKEN;

const {
  createTursoClient,
  decodeRows,
  decodeValue,
  encodeArg,
  normalizeTursoUrl,
  tursoConfigFromEnv,
  TursoError,
} = await import('../src/turso.js');
const { openDb } = await import('../src/db.js');

const FAKE_TOKEN = 'fake-token-for-tests';

function jsonResponse(body, status = 200) {
  return {
    ok: status >= 200 && status < 300,
    status,
    json: async () => body,
  };
}

function executeOk(result) {
  return {
    baton: null,
    base_url: null,
    results: [
      { type: 'ok', response: { type: 'execute', result } },
      { type: 'ok', response: { type: 'close' } },
    ],
  };
}

test('تحويل عنوان Turso: libsql وturso بيبقوا https', () => {
  assert.equal(
    normalizeTursoUrl('libsql://selsela-example.turso.io'),
    'https://selsela-example.turso.io',
  );
  assert.equal(
    normalizeTursoUrl('turso://selsela-example.turso.io/'),
    'https://selsela-example.turso.io',
  );
  assert.equal(
    normalizeTursoUrl('https://selsela-example.turso.io'),
    'https://selsela-example.turso.io',
  );
  assert.equal(
    normalizeTursoUrl('libsql://selsela-example.turso.io/v2/pipeline'),
    'https://selsela-example.turso.io',
  );
  assert.throws(() => normalizeTursoUrl('ftp://example.com'), TursoError);
  assert.throws(() => normalizeTursoUrl('مش عنوان'), /TURSO_DATABASE_URL/);
});

test('إعدادات Turso الناقصة بتفشل بصوت عالي ومش بتقع للمحلي', () => {
  assert.equal(tursoConfigFromEnv({}), null);
  assert.deepEqual(
    tursoConfigFromEnv({
      TURSO_DATABASE_URL: 'libsql://db.example.turso.io',
      TURSO_AUTH_TOKEN: FAKE_TOKEN,
    }),
    { url: 'https://db.example.turso.io', token: FAKE_TOKEN },
  );
  assert.throws(
    () => tursoConfigFromEnv({ TURSO_DATABASE_URL: 'libsql://db.example.turso.io' }),
    /TURSO_AUTH_TOKEN مش مضبوط/,
  );
  assert.throws(
    () => tursoConfigFromEnv({ TURSO_AUTH_TOKEN: FAKE_TOKEN }),
    /TURSO_DATABASE_URL مش مضبوط/,
  );
  // نفس الفشل بيحصل وقت فتح قاعدة البيانات.
  assert.throws(
    () => openDb({ env: { TURSO_DATABASE_URL: 'libsql://db.example.turso.io' } }),
    /إعدادات Turso ناقصة/,
  );
});

test('ترميز وفك قيم Hrana: أرقام كنصوص، نص، وفارغ', () => {
  assert.deepEqual(encodeArg('قراءة'), { type: 'text', value: 'قراءة' });
  assert.deepEqual(encodeArg(4281245291), { type: 'integer', value: '4281245291' });
  assert.deepEqual(encodeArg(1.5), { type: 'float', value: '1.5' });
  assert.deepEqual(encodeArg(true), { type: 'integer', value: '1' });
  assert.deepEqual(encodeArg(null), { type: 'null' });

  assert.equal(decodeValue({ type: 'integer', value: '4281245291' }), 4281245291);
  assert.equal(decodeValue({ type: 'text', value: 'قراءة' }), 'قراءة');
  assert.equal(decodeValue({ type: 'null' }), null);
  assert.equal(decodeValue({ type: 'float', value: '1.5' }), 1.5);
});

test('تنفيذ جملة: العنوان والتوكن والوسائط المكتوبة وقفل الاتصال', async () => {
  const calls = [];
  const fetchImpl = async (url, init) => {
    calls.push({ url, init });
    return jsonResponse(
      executeOk({
        cols: [
          { name: 'id', decltype: 'TEXT' },
          { name: 'weekly_goal', decltype: 'INTEGER' },
          { name: 'note', decltype: 'TEXT' },
        ],
        rows: [
          [
            { type: 'text', value: 'h1' },
            { type: 'integer', value: '3' },
            { type: 'null' },
          ],
        ],
        affected_row_count: 0,
        last_insert_rowid: null,
      }),
    );
  };
  const client = createTursoClient({
    url: 'libsql://db.example.turso.io',
    token: FAKE_TOKEN,
    fetchImpl,
  });
  const result = await client.execute('SELECT * FROM habits WHERE id = ? AND weekly_goal = ?', [
    'h1',
    3,
  ]);

  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'https://db.example.turso.io/v2/pipeline');
  assert.equal(calls[0].init.method, 'POST');
  assert.equal(calls[0].init.headers.Authorization, `Bearer ${FAKE_TOKEN}`);
  const body = JSON.parse(calls[0].init.body);
  assert.deepEqual(body.requests, [
    {
      type: 'execute',
      stmt: {
        sql: 'SELECT * FROM habits WHERE id = ? AND weekly_goal = ?',
        args: [
          { type: 'text', value: 'h1' },
          { type: 'integer', value: '3' },
        ],
      },
    },
    { type: 'close' },
  ]);
  assert.deepEqual(decodeRows(result), [{ id: 'h1', weekly_goal: 3, note: null }]);
});

test('أخطاء Turso: HTTP وخطأ جملة، من غير تسريب التوكن', async () => {
  const unauthorized = createTursoClient({
    url: 'libsql://db.example.turso.io',
    token: FAKE_TOKEN,
    fetchImpl: async () =>
      jsonResponse({ error: { message: 'unauthorized' } }, 401),
  });
  await assert.rejects(unauthorized.execute('SELECT 1'), (error) => {
    assert.match(error.message, /HTTP 401/);
    assert.match(error.message, /TURSO_AUTH_TOKEN/);
    assert.ok(!error.message.includes(FAKE_TOKEN));
    return true;
  });

  const statementError = createTursoClient({
    url: 'libsql://db.example.turso.io',
    token: FAKE_TOKEN,
    fetchImpl: async () =>
      jsonResponse({
        baton: null,
        base_url: null,
        results: [
          {
            type: 'error',
            error: { message: 'no such table: habits', code: 'SQLITE_ERROR' },
          },
          { type: 'ok', response: { type: 'close' } },
        ],
      }),
  });
  await assert.rejects(statementError.execute('SELECT * FROM habits'), /no such table/);

  const networkDown = createTursoClient({
    url: 'libsql://db.example.turso.io',
    token: FAKE_TOKEN,
    fetchImpl: async () => {
      throw new Error('fetch failed');
    },
  });
  await assert.rejects(networkDown.execute('SELECT 1'), /مش قادر أوصل لقاعدة بيانات Turso/);
});

test('المعاملة: batch واحدة BEGIN...COMMIT وROLLBACK مشروطة', async () => {
  const calls = [];
  const fetchImpl = async (url, init) => {
    calls.push(JSON.parse(init.body));
    const steps = calls[0].requests[0].batch.steps;
    return jsonResponse({
      baton: null,
      base_url: null,
      results: [
        {
          type: 'ok',
          response: {
            type: 'batch',
            result: {
              step_results: steps.map(() => ({
                cols: [],
                rows: [],
                affected_row_count: 1,
                last_insert_rowid: null,
              })),
              step_errors: steps.map(() => null),
            },
          },
        },
        { type: 'ok', response: { type: 'close' } },
      ],
    });
  };
  const client = createTursoClient({
    url: 'libsql://db.example.turso.io',
    token: FAKE_TOKEN,
    fetchImpl,
  });
  await client.transaction([
    { sql: 'DELETE FROM checkins WHERE user_id = ?', args: ['u1'] },
    { sql: 'DELETE FROM habits WHERE user_id = ?', args: ['u1'] },
  ]);

  assert.equal(calls.length, 1); // طلب HTTP واحد للمعاملة كلها
  const [batchRequest, closeRequest] = calls[0].requests;
  assert.equal(closeRequest.type, 'close');
  const steps = batchRequest.batch.steps;
  assert.deepEqual(
    steps.map((step) => step.stmt.sql),
    [
      'BEGIN',
      'DELETE FROM checkins WHERE user_id = ?',
      'DELETE FROM habits WHERE user_id = ?',
      'COMMIT',
      'ROLLBACK',
    ],
  );
  assert.equal(steps[0].condition, null);
  assert.deepEqual(steps[1].condition, { type: 'ok', step: 0 });
  assert.deepEqual(steps[2].condition, { type: 'ok', step: 1 });
  assert.deepEqual(steps[3].condition, { type: 'ok', step: 2 });
  assert.deepEqual(steps[4].condition, {
    type: 'not',
    cond: { type: 'ok', step: 3 },
  });
});

test('خطأ في خطوة من المعاملة بيترمي ومش بيعدي في صمت', async () => {
  const client = createTursoClient({
    url: 'libsql://db.example.turso.io',
    token: FAKE_TOKEN,
    fetchImpl: async () =>
      jsonResponse({
        baton: null,
        base_url: null,
        results: [
          {
            type: 'ok',
            response: {
              type: 'batch',
              result: {
                step_results: [{ cols: [], rows: [], affected_row_count: 0 }, null, null, null],
                step_errors: [
                  null,
                  { message: 'UNIQUE constraint failed', code: 'SQLITE_CONSTRAINT' },
                  null,
                  null,
                ],
              },
            },
          },
          { type: 'ok', response: { type: 'close' } },
        ],
      }),
  });
  await assert.rejects(
    client.transaction([{ sql: 'INSERT INTO users (id) VALUES (?)', args: ['u1'] }]),
    /UNIQUE constraint failed/,
  );
});

// --- Turso وهمية بتنفذ الـ pipeline على SQLite في الذاكرة ---
function fakeTursoFetch() {
  const raw = new DatabaseSync(':memory:');
  raw.exec('PRAGMA foreign_keys = ON;');

  const encodeCell = (value) => {
    if (value === null || value === undefined) return { type: 'null' };
    if (typeof value === 'number') {
      return Number.isInteger(value)
        ? { type: 'integer', value: String(value) }
        : { type: 'float', value: String(value) };
    }
    return { type: 'text', value: String(value) };
  };
  const decodeCell = (value) => decodeValue(value);

  function runStmt(stmt) {
    const args = (stmt.args ?? []).map(decodeCell);
    const sql = stmt.sql.trim();
    if (/^(BEGIN|COMMIT|ROLLBACK)/i.test(sql)) {
      raw.exec(sql);
      return { cols: [], rows: [], affected_row_count: 0, last_insert_rowid: null };
    }
    const prepared = raw.prepare(sql);
    if (/^(SELECT|PRAGMA|WITH)/i.test(sql)) {
      const rows = prepared.all(...args);
      const cols = prepared.columns().map((col) => ({
        name: col.name,
        decltype: null,
      }));
      return {
        cols,
        rows: rows.map((row) => cols.map((col) => encodeCell(row[col.name]))),
        affected_row_count: 0,
        last_insert_rowid: null,
      };
    }
    const result = prepared.run(...args);
    return {
      cols: [],
      rows: [],
      affected_row_count: Number(result.changes),
      last_insert_rowid: String(result.lastInsertRowid),
    };
  }

  function conditionHolds(condition, stepResults, stepErrors) {
    if (!condition) return true;
    if (condition.type === 'ok') {
      return stepResults[condition.step] != null && !stepErrors[condition.step];
    }
    if (condition.type === 'error') return Boolean(stepErrors[condition.step]);
    if (condition.type === 'not') {
      return !conditionHolds(condition.cond, stepResults, stepErrors);
    }
    throw new Error(`شرط غير معروف: ${condition.type}`);
  }

  return async (url, init) => {
    assert.equal(init.headers.Authorization, `Bearer ${FAKE_TOKEN}`);
    const { requests } = JSON.parse(init.body);
    const results = requests.map((request) => {
      try {
        if (request.type === 'close') {
          return { type: 'ok', response: { type: 'close' } };
        }
        if (request.type === 'execute') {
          return {
            type: 'ok',
            response: { type: 'execute', result: runStmt(request.stmt) },
          };
        }
        if (request.type === 'batch') {
          const stepResults = [];
          const stepErrors = [];
          for (const step of request.batch.steps) {
            if (!conditionHolds(step.condition, stepResults, stepErrors)) {
              stepResults.push(null);
              stepErrors.push(null);
              continue;
            }
            try {
              stepResults.push(runStmt(step.stmt));
              stepErrors.push(null);
            } catch (error) {
              stepResults.push(null);
              stepErrors.push({ message: error.message, code: 'SQLITE_ERROR' });
            }
          }
          return {
            type: 'ok',
            response: {
              type: 'batch',
              result: { step_results: stepResults, step_errors: stepErrors },
            },
          };
        }
        throw new Error(`طلب غير معروف: ${request.type}`);
      } catch (error) {
        return {
          type: 'error',
          error: { message: error.message, code: 'SQLITE_ERROR' },
        };
      }
    });
    return jsonResponse({ baton: null, base_url: null, results });
  };
}

test('السيرفر كله فوق Turso وهمية: صحة وحساب ومزامنة وseed', async () => {
  const { createServer } = await import('../src/server.js');
  const { seed, DEMO_EMAIL, DEMO_PASSWORD } = await import('../src/seed.js');
  const server = createServer({
    env: {
      TURSO_DATABASE_URL: 'libsql://db.example.turso.io',
      TURSO_AUTH_TOKEN: FAKE_TOKEN,
    },
    fetchImpl: fakeTursoFetch(),
  });
  await server.db.ready;
  assert.equal(server.db.kind, 'turso');
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  const api = async (path, { method = 'GET', token, body } = {}) => {
    const response = await fetch(`${base}${path}`, {
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    return { status: response.status, data: await response.json() };
  };

  try {
    const health = await api('/health');
    assert.equal(health.status, 200);
    assert.equal(health.data.ok, true);
    assert.equal(health.data.database, 'turso');

    const register = await api('/auth/register', {
      method: 'POST',
      body: { name: 'أحمد', email: 'ahmed@test.app', password: 'secret1' },
    });
    assert.equal(register.status, 201);

    const synced = await api('/sync', {
      method: 'POST',
      token: register.data.token,
      body: {
        habits: [
          {
            id: 'h1',
            name: 'تمرين',
            iconIndex: 2,
            colorValue: 4292903226,
            createdAt: '2026-12-01T08:00:00.000Z',
            updatedAt: '2026-12-20T08:00:00.000Z',
            doneDays: ['2026-12-19', '2026-12-20'],
            deleted: false,
            weeklyGoal: 3,
          },
        ],
      },
    });
    assert.equal(synced.status, 200);
    assert.equal(synced.data.habits[0].weeklyGoal, 3);
    assert.equal(synced.data.habits[0].colorValue, 4292903226);
    assert.deepEqual(synced.data.habits[0].doneDays, ['2026-12-19', '2026-12-20']);

    // الـ seed على Turso آمن ويتكرر، وحساب العرض بيدخل بعده.
    await seed(server.db, new Date('2026-12-20T12:00:00'));
    await seed(server.db, new Date('2026-12-20T12:00:00'));
    const login = await api('/auth/login', {
      method: 'POST',
      body: { email: DEMO_EMAIL, password: DEMO_PASSWORD },
    });
    assert.equal(login.status, 200);
    const habits = await api('/habits', { token: login.data.token });
    assert.equal(habits.data.habits.length, 4);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    await server.db.close();
  }
});
