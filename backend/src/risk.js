// حساب خطر كسر السلسلة — نموذج إحصائي بسيط وقابل للشرح.
//
// الفكرة: بنقدّر احتمال إن المستخدم ميسجّلش العادة النهاردة،
// من سلوكه اللي فات، بأربع عوامل موزونة مجموع أوزانها ١:
//
//   الخطر = 0.45 × (١ − نسبة إنجاز آخر ١٤ يوم)
//         + 0.20 × (١ − نسبة إنجاز نفس يوم الأسبوع تاريخيًا)
//         + 0.20 × (نسبة الفوات في آخر ٣ أيام)
//         + 0.15 × (عامل حماية السلسلة: 1 / (1 + طول السلسلة/٧))
//
// يعني: كل ما إنجازك قلّ، وكل ما اليوم ده من الأسبوع بيوقع منك،
// وكل ما فوّت قريب، الخطر يعلى. والسلسلة الطويلة بتحميك فتقلله.
// لو سجّلت النهاردة خلاص، الخطر بينزل لمستوى منخفض فورًا.
// الناتج محصور بين 0.02 و0.97 — مفيش يقين كامل في سلوك البشر.

const DAY_MS = 24 * 60 * 60 * 1000;
const WEEKDAY_NAMES = [
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
];

export function dayKey(date) {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function parseDayKey(key) {
  const [y, m, d] = key.split('-').map(Number);
  return new Date(y, m - 1, d);
}

export function addDays(date, days) {
  return new Date(date.getTime() + days * DAY_MS);
}

export function isValidDayKey(key) {
  if (typeof key !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(key)) return false;
  return dayKey(parseDayKey(key)) === key;
}

// السلسلة الحالية: بنمشي لورا من النهاردة (أو إمبارح لو لسه
// مسجلتش النهاردة — السلسلة لسه عايشة لحد آخر اليوم).
export function currentStreak(doneDays, today) {
  const done = doneDays instanceof Set ? doneDays : new Set(doneDays);
  let cursor = done.has(dayKey(today)) ? today : addDays(today, -1);
  let streak = 0;
  while (done.has(dayKey(cursor))) {
    streak += 1;
    cursor = addDays(cursor, -1);
  }
  return streak;
}

export function bestStreak(doneDays) {
  const sorted = [...doneDays].sort();
  let best = 0;
  let run = 0;
  let previous = null;
  for (const key of sorted) {
    if (previous && dayKey(addDays(parseDayKey(previous), 1)) === key) {
      run += 1;
    } else {
      run = 1;
    }
    best = Math.max(best, run);
    previous = key;
  }
  return best;
}

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

export function habitRisk(habit, today = new Date()) {
  const done = new Set(habit.doneDays);
  const todayKey = dayKey(today);
  const doneToday = done.has(todayKey);
  const streak = currentStreak(done, today);
  const factors = [];

  if (doneToday) {
    factors.push('سجّلت العادة النهاردة خلاص، السلسلة في أمان.');
    if (streak > 1) factors.push(`سلسلتك الحالية ${streak} يوم.`);
    return {
      habitId: habit.id,
      name: habit.name,
      risk: 0.05,
      level: 'منخفض',
      doneToday: true,
      factors,
    };
  }

  const created = habit.createdAt ? parseDayKey(dayKey(new Date(habit.createdAt))) : null;

  // ١) نسبة إنجاز آخر ١٤ يوم قبل النهاردة (أو من يوم إنشاء العادة).
  let eligible14 = 0;
  let done14 = 0;
  for (let i = 1; i <= 14; i += 1) {
    const day = addDays(today, -i);
    if (created && day < created) break;
    eligible14 += 1;
    if (done.has(dayKey(day))) done14 += 1;
  }
  const rate14 = eligible14 === 0 ? 0.5 : done14 / eligible14;
  if (eligible14 === 0) {
    factors.push('عادة جديدة، لسه بنجمّع بيانات عن نمطك فيها.');
  } else {
    factors.push(
      `نسبة إنجازك في آخر ${eligible14} يوم ${Math.round(rate14 * 100)}٪.`,
    );
  }

  // ٢) نمط نفس يوم الأسبوع في آخر ٨ أسابيع.
  let weekdayEligible = 0;
  let weekdayDone = 0;
  for (let week = 1; week <= 8; week += 1) {
    const day = addDays(today, -7 * week);
    if (created && day < created) break;
    weekdayEligible += 1;
    if (done.has(dayKey(day))) weekdayDone += 1;
  }
  const weekdayRate = weekdayEligible === 0 ? 0.5 : weekdayDone / weekdayEligible;
  if (weekdayEligible >= 2) {
    factors.push(
      `يوم ${WEEKDAY_NAMES[today.getDay()]} نسبة إنجازك فيه تاريخيًا ${Math.round(weekdayRate * 100)}٪.`,
    );
  }

  // ٣) الفوات القريب: آخر ٣ أيام.
  let recentEligible = 0;
  let recentMissed = 0;
  for (let i = 1; i <= 3; i += 1) {
    const day = addDays(today, -i);
    if (created && day < created) break;
    recentEligible += 1;
    if (!done.has(dayKey(day))) recentMissed += 1;
  }
  const recentMissRate = recentEligible === 0 ? 0 : recentMissed / recentEligible;
  if (recentMissed > 0) {
    factors.push(`فوّت ${recentMissed} من آخر ${recentEligible} أيام.`);
  }

  // ٤) حماية السلسلة الحالية.
  const streakFactor = 1 / (1 + streak / 7);
  if (streak > 0) {
    factors.push(`سلسلتك الحالية ${streak} يوم، وده بيقلل الخطر.`);
  } else {
    factors.push('مفيش سلسلة حالية تحميك، البداية من النهاردة.');
  }

  const raw =
    0.45 * (1 - rate14) +
    0.2 * (1 - weekdayRate) +
    0.2 * recentMissRate +
    0.15 * streakFactor;
  const risk = Math.round(clamp(raw, 0.02, 0.97) * 100) / 100;
  const level = risk >= 0.6 ? 'عالي' : risk >= 0.35 ? 'متوسط' : 'منخفض';

  return { habitId: habit.id, name: habit.name, risk, level, doneToday: false, factors };
}

export function allRisks(habits, today = new Date()) {
  return habits
    .map((habit) => habitRisk(habit, today))
    .sort((a, b) => b.risk - a.risk);
}
