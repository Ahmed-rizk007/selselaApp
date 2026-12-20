// المصادقة: تجزئة الباسورد بـ scrypt، وتوكنات JWT موقعة بـ HMAC —
// كلها من مكتبة crypto المدمجة في Node، من غير أي حزم خارجية.
import { createHmac, randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';

const DEV_SECRET = 'selsela-dev-secret-change-me';
let warnedAboutSecret = false;

export function jwtSecret() {
  const secret = process.env.JWT_SECRET;
  if (secret) return secret;
  if (!warnedAboutSecret) {
    warnedAboutSecret = true;
    console.warn(
      'تحذير: JWT_SECRET غير مضبوط، بنستخدم سر تطوير افتراضي. اضبطه في .env قبل أي استخدام حقيقي.',
    );
  }
  return DEV_SECRET;
}

// --- الباسورد ---
// بنخزن: scrypt$<salt>$<hash> — لكل مستخدم ملح عشوائي مختلف،
// فحتى لو اتنين عندهم نفس الباسورد، التجزئة المخزنة مختلفة.
export function hashPassword(password) {
  const salt = randomBytes(16).toString('hex');
  const hash = scryptSync(password, salt, 64).toString('hex');
  return `scrypt$${salt}$${hash}`;
}

export function verifyPassword(password, stored) {
  try {
    const [scheme, salt, expectedHex] = String(stored).split('$');
    if (scheme !== 'scrypt' || !salt || !expectedHex) return false;
    const actual = scryptSync(password, salt, 64);
    const expected = Buffer.from(expectedHex, 'hex');
    // مقارنة ثابتة الزمن عشان منسرّبش معلومات من توقيت الرد.
    return actual.length === expected.length && timingSafeEqual(actual, expected);
  } catch {
    return false;
  }
}

// --- JWT (HS256) ---
// التوكن = header.payload.signature، والتوقيع HMAC-SHA256 بالسر.
// السيرفر مش بيخزن جلسات: أي طلب معاه توكن سليم التوقيع وغير منتهي يعدّي.
function base64url(input) {
  return Buffer.from(input).toString('base64url');
}

export function signToken(user, secret = jwtSecret()) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const payload = base64url(
    JSON.stringify({
      sub: user.id,
      name: user.name,
      email: user.email,
      iat: now,
      exp: now + 7 * 24 * 60 * 60, // صلاحية ٧ أيام
    }),
  );
  const signature = createHmac('sha256', secret)
    .update(`${header}.${payload}`)
    .digest('base64url');
  return `${header}.${payload}.${signature}`;
}

export function verifyToken(token, secret = jwtSecret()) {
  try {
    const [header, payload, signature] = String(token).split('.');
    if (!header || !payload || !signature) return null;
    const expected = createHmac('sha256', secret)
      .update(`${header}.${payload}`)
      .digest();
    const actual = Buffer.from(signature, 'base64url');
    if (actual.length !== expected.length || !timingSafeEqual(actual, expected)) {
      return null;
    }
    const claims = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8'));
    if (!claims.sub || typeof claims.exp !== 'number') return null;
    if (claims.exp < Math.floor(Date.now() / 1000)) return null;
    return claims;
  } catch {
    return null;
  }
}
