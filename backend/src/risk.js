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
export function normalizeWeeklyGoal(value) {
  const parsed = Number.isFinite(value) ? Math.trunc(value) : 7;
  return Math.min(7, Math.max(1, parsed));
}

// بداية الأسبوع (السبت) — نفس تعريف التطبيق بالظبط.
export function weekStart(date) {
  const offset = (date.getDay() + 1) % 7; // السبت=0 ... الجمعة=6
  return addDays(parseDayKey(dayKey(date)), -offset);
}

export function countInWeek(doneDays, start) {
  const done = doneDays instanceof Set ? doneDays : new Set(doneDays);
  let total = 0;
  for (let i = 0; i < 7; i += 1) {
    if (done.has(dayKey(addDays(start, i)))) total += 1;
  }
  return total;
}

export function currentWeekCount(doneDays, today) {
  return countInWeek(doneDays, weekStart(today));
}

export function goalMetThisWeek(doneDays, weeklyGoal, today) {
  return currentWeekCount(doneDays, today) >= normalizeWeeklyGoal(weeklyGoal);
}

export function currentStreak(doneDays, today, weeklyGoal = 7, createdAt = null) {
  const done = doneDays instanceof Set ? doneDays : new Set(doneDays);
  const goal = normalizeWeeklyGoal(weeklyGoal);
  if (goal < 7) {
    // سلسلة أسبوعية: أسابيع متتالية حققت الهدف، والحالي المفتوح
    // لو لسه ما حققش مش بيكسرها.
    let cursor = weekStart(today);
    if (countInWeek(done, cursor) < goal) cursor = addDays(cursor, -7);
    const firstWeek = createdAt ? weekStart(new Date(createdAt)) : null;
    let weeks = 0;
    while (countInWeek(done, cursor) >= goal) {
      if (firstWeek && cursor < firstWeek) break;
      weeks += 1;
      cursor = addDays(cursor, -7);
    }
    return weeks;
  }
  let cursor = done.has(dayKey(today)) ? today : addDays(today, -1);
  let streak = 0;
  while (done.has(dayKey(cursor))) {
    streak += 1;
    cursor = addDays(cursor, -1);
  }
  return streak;
}

export function bestStreak(doneDays, weeklyGoal = 7, createdAt = null, today = new Date()) {
  const goal = normalizeWeeklyGoal(weeklyGoal);
  if (goal < 7) {
    if (doneDays.length === 0) return 0;
    const earliest = createdAt
      ? new Date(createdAt)
      : parseDayKey([...doneDays].sort()[0]);
    let cursor = weekStart(earliest);
    const lastWeek = weekStart(today);
    let best = 0;
    let run = 0;
    while (cursor <= lastWeek) {
      if (countInWeek(doneDays, cursor) >= goal) {
        run += 1;
        best = Math.max(best, run);
      } else if (cursor < lastWeek) {
        run = 0;
      }
      cursor = addDays(cursor, 7);
    }
    return best;
  }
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
  const goal = normalizeWeeklyGoal(habit.weeklyGoal);
  const weekCount = currentWeekCount(done, today);
  const goalMet = weekCount >= goal;
  const streak = currentStreak(done, today, goal, habit.createdAt);
  const factors = [];

  if (doneToday || goalMet) {
    factors.push(
      doneToday
        ? 'سجّلت العادة النهاردة خلاص، السلسلة في أمان.'
        : `حققت هدف الأسبوع (${weekCount} من ${goal} مرات)، مش لازم تسجّل النهاردة.`,
    );
    if (streak > 1) {
      factors.push(
        goal < 7
          ? `سلسلتك الحالية ${streak} أسبوع محقق الهدف.`
          : `سلسلتك الحالية ${streak} يوم.`,
      );
    }
    return {
      habitId: habit.id,
      name: habit.name,
      risk: 0.05,
      level: 'منخفض',
      doneToday,
      weeklyGoal: goal,
      weekCount,
      goalMetThisWeek: goalMet,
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
  const expected14 = (goal * eligible14) / 7;
  const rate14 = eligible14 === 0 ? 0.5 : Math.min(1, done14 / expected14);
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
  let weekdayRate = weekdayEligible === 0 ? 0.5 : weekdayDone / weekdayEligible;
  if (goal < 7) {
    let weeksEligible = 0;
    let weeksMet = 0;
    for (let week = 1; week <= 8; week += 1) {
      const start = addDays(weekStart(today), -7 * week);
      if (created && start < weekStart(created)) break;
      weeksEligible += 1;
      if (countInWeek(done, start) >= goal) weeksMet += 1;
    }
    weekdayRate = weeksEligible === 0 ? 0.5 : weeksMet / weeksEligible;
    if (weeksEligible >= 2) {
      factors.push(`حققت هدف الأسبوع في ${weeksMet} من آخر ${weeksEligible} أسابيع.`);
    }
  } else if (weekdayEligible >= 2) {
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
  let recentMissRate = recentEligible === 0 ? 0 : recentMissed / recentEligible;
  if (goal < 7) {
    const needed = goal - weekCount;
    const daysLeft = 7 - ((today.getDay() + 1) % 7);
    recentMissRate = needed > daysLeft ? 1 : needed / daysLeft;
    factors.push(
      `سجّلت ${weekCount} من ${goal} مرات الأسبوع ده، ولسه ناقصك ${needed} قبل آخر الأسبوع.`,
    );
  } else if (recentMissed > 0) {
    factors.push(`فوّت ${recentMissed} من آخر ${recentEligible} أيام.`);
  }

  // ٤) حماية السلسلة الحالية.
  const streakFactor = 1 / (1 + streak / (goal < 7 ? 4 : 7));
  if (streak > 0) {
    factors.push(
      goal < 7
        ? `سلسلتك الحالية ${streak} أسبوع محقق الهدف، وده بيقلل الخطر.`
        : `سلسلتك الحالية ${streak} يوم، وده بيقلل الخطر.`,
    );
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

  return {
    habitId: habit.id,
    name: habit.name,
    risk,
    level,
    doneToday: false,
    weeklyGoal: goal,
    weekCount,
    goalMetThisWeek: false,
    factors,
  };
}

export function allRisks(habits, today = new Date()) {
  return habits
    .map((habit) => habitRisk(habit, today))
    .sort((a, b) => b.risk - a.risk);
}
