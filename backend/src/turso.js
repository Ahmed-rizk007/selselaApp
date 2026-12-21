// عميل Turso عبر HTTP الرسمي (SQL over HTTP) من غير أي مكتبات:
// POST /v2/pipeline بهيدر Authorization: Bearer <token>،
// وكل طلب بيقفل الاتصال بـ { type: 'close' } في آخره.
// المرجع: https://docs.turso.tech/sdk/http/reference
//
// ملحوظة المعاملات (transactions): المعاملة ليها مهلة ٥ ثوانٍ على
// Turso، فبنبعتها كلها في طلب pipeline واحد كـ batch مشروطة:
// BEGIN ← الجمل (كل واحدة مشروطة بنجاح اللي قبلها) ← COMMIT
// مشروطة بنجاح آخر جملة، وROLLBACK مشروطة بعدم نجاح الـ COMMIT.
// كده أي خطأ في النص بيوقف اللي بعده ويرجع بالمعاملة كلها.

export class TursoError extends Error {
  constructor(message, { status, code } = {}) {
    super(message);
    this.name = 'TursoError';
    this.status = status;
    this.code = code;
  }
}

// تحويل عنوان قاعدة البيانات لعنوان HTTPS اللي الـ HTTP API بيشتغل عليه:
// libsql:// و turso:// بيتبدلوا بـ https:// زي ما الوثائق بتقول.
export function normalizeTursoUrl(rawUrl) {
  const raw = String(rawUrl ?? '').trim();
  if (!raw) {
    throw new TursoError('TURSO_DATABASE_URL فاضي. حط عنوان قاعدة بيانات Turso.');
  }
  let url;
  try {
    url = new URL(raw);
  } catch {
    throw new TursoError(
      'TURSO_DATABASE_URL مش عنوان سليم. انسخه زي ما هو من لوحة تحكم Turso (بيبدأ بـ libsql://).',
    );
  }
  const isLocalhost = url.hostname === 'localhost' || url.hostname === '127.0.0.1';
  // ملحوظة: url.protocol = 'https:' بيفشل بصمت مع مخططات غير قياسية
  // زي libsql:، فبنبني العنوان يدويًا من الـ host.
  let scheme;
  if (url.protocol === 'libsql:' || url.protocol === 'turso:' || url.protocol === 'https:') {
    scheme = 'https';
  } else if (url.protocol === 'http:' && isLocalhost) {
    scheme = 'http';
  } else if (url.protocol === 'http:' && !isLocalhost) {
    throw new TursoError(
      'TURSO_DATABASE_URL لازم يكون libsql:// أو turso:// أو https:// — الـ http العادي مش آمن للتوكن.',
    );
  } else {
    throw new TursoError(
      `TURSO_DATABASE_URL بيبدأ بـ ${url.protocol}// وده مش مدعوم. لازم libsql:// أو turso:// أو https://.`,
    );
  }
  // لو حد لزق العنوان كامل بمسار الـ pipeline نشيله، ونشيل أي / في الآخر.
  let path = url.pathname.replace(/\/+$/, '');
  if (path.endsWith('/v2/pipeline')) path = path.slice(0, -'/v2/pipeline'.length);
  return `${scheme}://${url.host}${path}`;
}

// قراءة إعدادات Turso من البيئة. الحالتين بس المسموح بيهم:
// الاتنين مضبوطين (نشغّل Turso) أو الاتنين مش موجودين (محلي).
// واحد بس مضبوط = خطأ واضح، عمرنا ما نقع للمحلي في صمت.
export function tursoConfigFromEnv(env = process.env) {
  const url = typeof env.TURSO_DATABASE_URL === 'string'
    ? env.TURSO_DATABASE_URL.trim()
    : '';
  const token = typeof env.TURSO_AUTH_TOKEN === 'string'
    ? env.TURSO_AUTH_TOKEN.trim()
    : '';
  if (!url && !token) return null;
  if (url && !token) {
    throw new TursoError(
      'إعدادات Turso ناقصة: TURSO_DATABASE_URL مضبوط لكن TURSO_AUTH_TOKEN مش مضبوط. ' +
        'حط الاتنين مع بعض، أو شيل الاتنين عشان تشتغل على قاعدة البيانات المحلية.',
    );
  }
  if (!url && token) {
    throw new TursoError(
      'إعدادات Turso ناقصة: TURSO_AUTH_TOKEN مضبوط لكن TURSO_DATABASE_URL مش مضبوط. ' +
        'حط الاتنين مع بعض، أو شيل الاتنين عشان تشتغل على قاعدة البيانات المحلية.',
    );
  }
  return { url: normalizeTursoUrl(url), token };
}

// ترميز قيمة كوسيط (arg) في شكل Hrana: النوع + القيمة كنص دايمًا
// عشان الأرقام الكبيرة متضيعش دقتها في JSON.
export function encodeArg(value) {
  if (value === null || value === undefined) return { type: 'null' };
  if (typeof value === 'boolean') {
    return { type: 'integer', value: value ? '1' : '0' };
  }
  if (typeof value === 'bigint') return { type: 'integer', value: String(value) };
  if (typeof value === 'number') {
    if (!Number.isFinite(value)) {
      throw new TursoError(`قيمة رقمية غير سليمة لقاعدة البيانات: ${value}`);
    }
    return Number.isInteger(value)
      ? { type: 'integer', value: String(value) }
      : { type: 'float', value: String(value) };
  }
  return { type: 'text', value: String(value) };
}

// فك قيمة راجعة من Turso لقيمة JavaScript عادية.
export function decodeValue(value) {
  if (!value || typeof value !== 'object') return null;
  switch (value.type) {
    case 'null':
      return null;
    case 'integer':
    case 'float':
      return Number(value.value);
    case 'text':
      return value.value;
    case 'blob':
      return value.base64 ?? null;
    default:
      return value.value ?? null;
  }
}

// تحويل نتيجة جملة (cols + rows) لصفوف كائنات زي node:sqlite بالظبط.
export function decodeRows(result) {
  const cols = (result?.cols ?? []).map((col) => col?.name);
  return (result?.rows ?? []).map((row) => {
    const obj = {};
    row.forEach((cell, index) => {
      if (cols[index]) obj[cols[index]] = decodeValue(cell);
    });
    return obj;
  });
}

function toStmt({ sql, args = [] }) {
  return { sql, args: args.map(encodeArg) };
}

export function createTursoClient({ url, token, fetchImpl = fetch, timeoutMs = 15000 }) {
  const baseUrl = normalizeTursoUrl(url);
  if (!token) {
    throw new TursoError('TURSO_AUTH_TOKEN مش مضبوط.');
  }

  // طلب pipeline واحد: العمليات المطلوبة + قفل الاتصال في الآخر.
  async function pipeline(requests) {
    let response;
    try {
      response = await fetchImpl(`${baseUrl}/v2/pipeline`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          requests: [...requests, { type: 'close' }],
        }),
        signal: AbortSignal.timeout(timeoutMs),
      });
    } catch (error) {
      // من غير ما نطبع التوكن أو العنوان الكامل في أي رسالة.
      throw new TursoError(
        `مش قادر أوصل لقاعدة بيانات Turso (${error?.name === 'TimeoutError' ? 'انتهت المهلة' : 'مشكلة شبكة'}). ` +
          'اتأكد من النت ومن TURSO_DATABASE_URL.',
      );
    }

    let body = null;
    try {
      body = await response.json();
    } catch {
      body = null;
    }
    if (!response.ok) {
      const serverMessage = body?.error?.message ?? body?.message ?? '';
      const hint =
        response.status === 401 || response.status === 403
          ? ' غالبًا TURSO_AUTH_TOKEN غلط أو منتهي — اعمل توكن جديد من لوحة تحكم Turso.'
          : '';
      throw new TursoError(
        `Turso ردت بخطأ HTTP ${response.status}${serverMessage ? `: ${serverMessage}` : ''}.${hint}`,
        { status: response.status, code: body?.error?.code },
      );
    }
    if (!body || !Array.isArray(body.results)) {
      throw new TursoError('رد Turso مش بالشكل المتوقع (مفيش results).');
    }
    return body.results;
  }

  function unwrapExecute(result) {
    if (!result || result.type === 'error') {
      throw new TursoError(
        `خطأ من قاعدة بيانات Turso: ${result?.error?.message ?? 'خطأ غير معروف'}`,
        { code: result?.error?.code },
      );
    }
    if (result.response?.type !== 'execute') {
      throw new TursoError('رد Turso مش بالشكل المتوقع (مش نتيجة execute).');
    }
    return result.response.result;
  }

  // تنفيذ جملة واحدة ورجوع نتيجتها الخام (cols/rows/affected_row_count).
  async function execute(sql, args = []) {
    const results = await pipeline([{ type: 'execute', stmt: toStmt({ sql, args }) }]);
    return unwrapExecute(results[0]);
  }

  // تنفيذ كذا جملة في طلب واحد (من غير معاملة): لإنشاء الجداول مثلًا.
  async function executeMany(statements) {
    if (statements.length === 0) return [];
    const results = await pipeline(
      statements.map((statement) => ({ type: 'execute', stmt: toStmt(statement) })),
    );
    return statements.map((_, index) => unwrapExecute(results[index]));
  }

  // معاملة ذرّية: BEGIN + الجمل + COMMIT في batch واحدة مشروطة،
  // وROLLBACK لو الـ COMMIT منجحش. كله في طلب HTTP واحد عشان
  // مهلة المعاملة على Turso خمس ثوانٍ بس.
  async function transaction(statements) {
    if (statements.length === 0) return [];
    const steps = [{ stmt: { sql: 'BEGIN' }, condition: null }];
    statements.forEach((statement, index) => {
      steps.push({
        stmt: toStmt(statement),
        condition: { type: 'ok', step: index }, // BEGIN أو الجملة اللي قبلها
      });
    });
    const commitStep = steps.length;
    steps.push({
      stmt: { sql: 'COMMIT' },
      condition: { type: 'ok', step: commitStep - 1 },
    });
    steps.push({
      stmt: { sql: 'ROLLBACK' },
      condition: { type: 'not', cond: { type: 'ok', step: commitStep } },
    });

    const results = await pipeline([{ type: 'batch', batch: { steps } }]);
    const first = results[0];
    if (!first || first.type === 'error') {
      throw new TursoError(
        `خطأ من قاعدة بيانات Turso: ${first?.error?.message ?? 'خطأ غير معروف'}`,
        { code: first?.error?.code },
      );
    }
    if (first.response?.type !== 'batch') {
      throw new TursoError('رد Turso مش بالشكل المتوقع (مش نتيجة batch).');
    }
    const { step_results: stepResults = [], step_errors: stepErrors = [] } =
      first.response.result ?? {};
    // أول خطأ حقيقي (مش خطأ الـ ROLLBACK نفسه) هو اللي يترمي.
    for (let index = 0; index < stepErrors.length - 1; index += 1) {
      if (stepErrors[index]) {
        throw new TursoError(
          `خطأ من قاعدة بيانات Turso: ${stepErrors[index].message ?? 'خطأ غير معروف'}`,
          { code: stepErrors[index].code },
        );
      }
    }
    return statements.map((_, index) => stepResults[index + 1]);
  }

  return { baseUrl, execute, executeMany, transaction };
}
