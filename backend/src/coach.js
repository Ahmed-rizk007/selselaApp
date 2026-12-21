// المدرب الذكي: بيحوّل أرقام المستخدم لنصيحة عربية مفهومة.
//
// مسارات بالترتيب:
//  ١) المزود الأساسي (AI_API_KEY، غالبًا Gemini المجاني): بنبعت
//     الإحصائيات لنموذج لغوي عبر API متوافقة مع OpenAI، والمفتاح
//     عايش على السيرفر بس — عمره ما يوصل للتطبيق.
//  ٢) مزود احتياطي اختياري (AI2_API_KEY، مثلًا Groq بخطته المجانية)
//     بنفس الواجهة: لو الأساسي فشل (حصة/ضغط/مهلة) بنجرّبه قبل
//     المحلي. لو متغيرات AI2 مش مضبوطة، السلوك زي ما هو بالظبط.
//  ٣) لو مفيش مفاتيح أو الخدمات وقعت، محرك محلي بيولّد النصيحة
//     من نفس الإحصائيات بقواعد واضحة، فالميزة شغالة دايمًا
//     حتى من غير إنترنت (مهم وقت العرض).
import {
  addDays,
  allRisks,
  bestStreak,
  currentStreak,
  currentWeekCount,
  dayKey,
  normalizeWeeklyGoal,
} from './risk.js';

export function computeStats(habits, today = new Date()) {
  const risks = allRisks(habits, today);
  const todayKey = dayKey(today);
  const doneToday = habits.filter((h) => h.doneDays.includes(todayKey)).length;

  // نسبة الإنجاز في نافذة أيام فائتة (الأوفست ١ = إمبارح)،
  // مقاسة على الهدف الأسبوعي: هدف ٣ وتسجيل ٣ في أسبوع = ١٠٠٪.
  const rateInWindow = (done, fromOffset, toOffset, weeklyGoal = 7) => {
    let doneCount = 0;
    for (let i = fromOffset; i <= toOffset; i += 1) {
      if (done.has(dayKey(addDays(today, -i)))) doneCount += 1;
    }
    const eligible = toOffset - fromOffset + 1;
    const expected = (normalizeWeeklyGoal(weeklyGoal) * eligible) / 7;
    return Math.round(Math.min(1, doneCount / expected) * 100) / 100;
  };

  const perHabit = habits.map((habit) => {
    const done = new Set(habit.doneDays);
    const weeklyGoal = normalizeWeeklyGoal(habit.weeklyGoal);
    const weekCount = currentWeekCount(done, today);
    return {
      id: habit.id,
      name: habit.name,
      weeklyGoal,
      weekCount,
      goalMetThisWeek: weekCount >= weeklyGoal,
      completion7: rateInWindow(done, 1, 7, weeklyGoal),
      previousCompletion7: rateInWindow(done, 8, 14, weeklyGoal),
      completion14: rateInWindow(done, 1, 14, weeklyGoal),
      currentStreak: currentStreak(done, today, weeklyGoal, habit.createdAt),
      bestStreak: bestStreak(habit.doneDays, weeklyGoal, habit.createdAt, today),
      totalCheckins: habit.doneDays.length,
      doneToday: done.has(todayKey),
    };
  });

  // كسر التعادل حتمي: الإنجاز، بعده السلسلة الحالية، بعده إجمالي التسجيلات.
  const byCompletion = [...perHabit].sort(
    (a, b) =>
      b.completion14 - a.completion14 ||
      b.currentStreak - a.currentStreak ||
      b.totalCheckins - a.totalCheckins,
  );
  const totalCheckins = perHabit.reduce((sum, h) => sum + h.totalCheckins, 0);
  const average = (key) =>
    perHabit.length === 0
      ? 0
      : Math.round((perHabit.reduce((sum, h) => sum + h[key], 0) / perHabit.length) * 100) / 100;

  return {
    totalHabits: habits.length,
    doneToday,
    todayProgress: habits.length === 0 ? 0 : Math.round((doneToday / habits.length) * 100) / 100,
    totalCheckins,
    completion7: average('completion7'),
    previousCompletion7: average('previousCompletion7'),
    completion14: average('completion14'),
    bestCurrentStreak: perHabit.reduce((max, h) => Math.max(max, h.currentStreak), 0),
    bestHabit: byCompletion[0] ?? null,
    weakestHabit: byCompletion.length > 1 ? byCompletion[byCompletion.length - 1] : null,
    satisfiedToday: perHabit.filter((h) => h.doneToday || h.goalMetThisWeek).length,
    topRisk: risks.find((r) => !r.doneToday && !r.goalMetThisWeek) ?? null,
    remainingRisks: risks.filter((r) => !r.doneToday && !r.goalMetThisWeek),
    risks,
    habits: perHabit,
  };
}

function percent(value) {
  return `${Math.round(value * 100)}٪`;
}

// وحدة السلسلة: أيام للعادة اليومية، أسابيع محققة الهدف للمرنة.
function streakUnit(habit) {
  return habit.weeklyGoal < 7 ? 'أسبوع' : 'يوم';
}

// تطبيع النص العربي عشان اختلاف الهمزات والتاء المربوطة
// ميبوّظش فهم السؤال: «إنجازي» و«انجازى» و«إنجازى» واحد.
function normalizeArabic(value) {
  return String(value ?? '')
    .toLowerCase()
    .replace(/[ً-ٰٟ]/g, '')
    .replace(/ـ/g, '')
    .replace(/[إأآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)))
    .replace(/[^\p{L}\p{N}\s]/gu, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

// مرادفات شائعة لعادات العرض، عشان «الجيم» و«الميه» يتفهموا.
const HABIT_SYNONYMS = [
  { words: ['رياضه', 'جيم', 'تمرينات'], nameIncludes: 'تمرين' },
  { words: ['كتاب', 'قرايه'], nameIncludes: 'قراءه' },
  { words: ['ميه', 'مايه', 'شرب'], nameIncludes: 'ماء' },
  { words: ['هدوء', 'استرخاء'], nameIncludes: 'تامل' },
];

const NAME_STOP_WORDS = new Set([
  'دقيقه', 'دقايق', 'لتر', 'صفحه', 'صفحات', 'مره', 'مرات', 'يوم', 'كل',
]);

function findMentionedHabit(stats, normalizedText) {
  // بنشيل «ال» التعريف من أول الكلمات: «التمرين» و«تمرين» واحد.
  const stripAl = (w) => (w.startsWith('ال') && w.length > 4 ? w.slice(2) : w);
  const tokens = new Set(normalizedText.split(' ').map(stripAl));
  for (const habit of stats.habits) {
    const nameWords = normalizeArabic(habit.name)
      .split(' ')
      .map(stripAl)
      .filter((w) => w.length >= 3 && !/^\d+$/.test(w) && !NAME_STOP_WORDS.has(w));
    if (nameWords.some((w) => tokens.has(w))) return habit;
  }
  for (const synonym of HABIT_SYNONYMS) {
    if (!synonym.words.some((w) => tokens.has(w))) continue;
    const habit = stats.habits.find((h) =>
      normalizeArabic(h.name).includes(synonym.nameIncludes),
    );
    if (habit) return habit;
  }
  return null;
}

// المحرك المحلي: نصيحة مبنية على أرقام المستخدم الفعلية،
// وبيفهم نية السؤال (إنجاز آخر فترة / تركيز / خطر / عادة بعينها /
// تحفيز) بدل ما يرد بنفس الملخص على كل حاجة.
export function localCoachReply(stats, message = '') {
  const text = normalizeArabic(message);

  if (stats.totalHabits === 0) {
    return 'لسه معندكش عادات متسجلة. ابدأ بعادة واحدة صغيرة تقدر تعملها كل يوم، زي قراءة ١٠ دقايق، والسلسلة هتكبر لوحدها.';
  }

  const isGreeting =
    /سلام|اهلا|هلا|مرحبا|ازيك|هاي|صباح|مساء/.test(text) && text.length < 30;
  const wantsHelp = /بتعمل ايه|تقدر تعمل|اسالك عن ايه|ساعدني افهمك|انت مين/.test(text);
  const wantsThanks = /شكرا|تسلم|تمام كده|خلاص فهمت/.test(text);
  const wantsToday =
    /انجزته|انجزت|عملت ايه النهارده|سجلت ايه|خلصت ايه|انجاز النهارده|انجازي النهارده/.test(text);
  const wantsProgress =
    /انجاز|التزام|اخر فتره|اخر اسبوع|الاسبوع ده|تطور|تحسنت|اتحسنت|عامل ايه|اخباري|احصائ|تقدمي|نسبتي|ماشي ازاي|ادائي/.test(text);
  const wantsFocus =
    /اركز|تركيز|اولويه|تنصحني|نصيحه|انصحني|نصيحتك|ابدا بايه|ابدا منين|اعمل ايه|اخد بالي|خد بالي|انتباه|خطه|النهارده اعمل|المفروض اعمل/.test(text);
  const wantsRisk = /خطر|هتقع|اكسر|ليه.*عالي|سبب|مهدد/.test(text);
  const wantsWeakest = /اضعف|اسو|اوحش|اقل عاده|اقل التزام|بتقع مني|بفوت/.test(text);
  const wantsBest = /اقوي|احسن عاده|افضل عاده|انجح/.test(text);
  const wantsStreak = /سلسله|سلاسل|ستريك|اطول/.test(text);
  const wantsMotivation =
    /مش قادر|تعبان|زهقت|محبط|احباط|كسلان|مش عايز|هبطل|استسلم|شجعني|حفزني/.test(text);
  const wantsNewHabit =
    /عاده جديده|اقترح|ابدا عاده|ازود|اضيف|اضيفها|عادات.*يومي|يومي.*عادات|احسن يومي|تحسن منه|عادات جديده/.test(text);
  const mentioned = findMentionedHabit(stats, text);
  const mentionedRisk = mentioned
    ? stats.risks.find((r) => r.habitId === mentioned.id)
    : null;

  const parts = [];
  if (isGreeting) parts.push('أهلًا بيك!');

  const greetingOnly =
    isGreeting && !wantsHelp && !wantsThanks && !wantsProgress && !wantsFocus &&
    !wantsRisk && !wantsWeakest && !wantsBest && !wantsStreak &&
    !wantsMotivation && !wantsNewHabit && !wantsToday && !mentioned;

  if (greetingOnly) {
    parts.push(
      'أنا مدربك الذكي، بحلّل عاداتك وسلاسلك من بياناتك. اسألني مثلًا: «إنجازي آخر فترة عامل إيه؟» أو «تنصحني بإيه النهاردة؟» أو «ليه خطر التمرين عالي؟».',
    );
  } else if (wantsHelp) {
    parts.push(
      'أنا بحلّل عاداتك وسلاسلك من بياناتك. اسألني مثلًا: «إنجازي آخر فترة عامل إيه؟» أو «أركز على إيه النهاردة؟» أو «ليه خطر التمرين عالي؟»، وأنا أجاوبك بأرقامك الفعلية.',
    );
  } else if (wantsThanks && !wantsProgress && !wantsFocus && !mentioned) {
    parts.push('العفو، أنا معاك. سجّل عاداتك النهاردة وارجع اسألني في أي وقت.');
  } else if (mentioned && mentionedRisk && (wantsRisk || /ليه|عامل|اخبار|وضع/.test(text))) {
    parts.push(
      `«${mentioned.name}» ${mentioned.doneToday ? 'متسجلة النهاردة وسلسلتها في أمان' : mentioned.goalMetThisWeek ? `حققت هدف أسبوعها (${mentioned.weekCount} من ${mentioned.weeklyGoal} مرات)، مش لازم تتسجل النهاردة` : `لسه متسجلتش النهاردة، واحتمال كسر سلسلتها ${percent(mentionedRisk.risk)} (${mentionedRisk.level})`}.`,
    );
    parts.push(mentionedRisk.factors.join(' '));
    if (!mentioned.doneToday && !mentioned.goalMetThisWeek) {
      parts.push('لو عملتها بنسخة مصغّرة النهاردة، السلسلة هتعيش وده أهم من الكمال.');
    }
  } else if (wantsToday) {
    const doneNames = stats.habits.filter((h) => h.doneToday).map((h) => `«${h.name}»`);
    const remainingNames = stats.habits
      .filter((h) => !h.doneToday && !h.goalMetThisWeek)
      .map((h) => `«${h.name}»`);
    const goalMetNames = stats.habits
      .filter((h) => !h.doneToday && h.goalMetThisWeek)
      .map((h) => `«${h.name}»`);
    parts.push(
      `النهاردة سجّلت ${stats.doneToday} من ${stats.totalHabits} عادات${doneNames.length ? `: ${doneNames.join('، ')}` : ''}.`,
    );
    if (goalMetNames.length > 0) {
      parts.push(`و${goalMetNames.join('، ')} حققت هدف أسبوعها خلاص، مش لازم تتسجل النهاردة.`);
    }
    if (remainingNames.length > 0) {
      parts.push(`اللي لسه فاضل: ${remainingNames.join('، ')}.`);
    } else {
      parts.push('كده عاداتك كلها في أمان النهاردة، سلاسلك محمية.');
    }
  } else if (wantsProgress) {
    const delta = Math.round((stats.completion7 - stats.previousCompletion7) * 100);
    const trend =
      delta >= 5
        ? `يعني اتحسّنت ${delta} نقطة عن الأسبوع اللي قبله`
        : delta <= -5
          ? `يعني تراجعت ${Math.abs(delta)} نقطة عن الأسبوع اللي قبله`
          : 'يعني مستواك ثابت تقريبًا مقارنة بالأسبوع اللي قبله';
    parts.push(
      `آخر ٧ أيام نسبة إنجازك ${percent(stats.completion7)}، مقابل ${percent(stats.previousCompletion7)} في الـ٧ اللي قبلهم — ${trend}. وعلى آخر أسبوعين النسبة ${percent(stats.completion14)}.`,
    );
    if (stats.bestHabit) {
      parts.push(
        `أقوى عادة عندك «${stats.bestHabit.name}» (${percent(stats.bestHabit.completion14)} آخر أسبوعين، وسلسلتها الحالية ${stats.bestHabit.currentStreak} ${streakUnit(stats.bestHabit)}).`,
      );
    }
    if (stats.weakestHabit) {
      parts.push(
        `واللي تاخد بالك منه «${stats.weakestHabit.name}»: إنجازها ${percent(stats.weakestHabit.completion14)} بس آخر أسبوعين، وهي اللي ساحبة نسبتك لتحت.`,
      );
    }
    parts.push(
      `النهاردة سجّلت ${stats.doneToday} من ${stats.totalHabits} عادات لحد دلوقتي.`,
    );
  } else if (wantsFocus) {
    if (stats.remainingRisks.length === 0) {
      parts.push(
        `مش محتاج تركز على حاجة تانية النهاردة — عاداتك كلها متسجلة أو محققة هدف أسبوعها، وسلاسلك كلها في أمان.`,
      );
    } else {
      const [first, ...rest] = stats.remainingRisks;
      parts.push(
        `ركّز الأول على «${first.name}»، لأن احتمال كسر سلسلتها النهاردة ${percent(first.risk)} (${first.level}) وهو الأعلى. ${first.factors[0] ?? ''}`,
      );
      if (rest.length > 0) {
        parts.push(
          `بعدها بالترتيب: ${rest.map((r) => `«${r.name}» (${percent(r.risk)})`).join('، ثم ')}.`,
        );
      }
      parts.push(
        'ابدأ بالأولى دلوقتي ولو بنسخة مصغّرة منها، تسجيل اليوم أهم من إنك تعملها كاملة.',
      );
    }
  } else if (wantsWeakest && stats.weakestHabit) {
    const w = stats.weakestHabit;
    parts.push(
      `أضعف عادة عندك «${w.name}»: إنجازها ${percent(w.completion14)} آخر أسبوعين وسلسلتها الحالية ${w.currentStreak} ${streakUnit(w)}.`,
    );
    parts.push(
      'الحل مش تزود مجهود، الحل تصغّرها أو تربطها بوقت ثابت في يومك لحد ما تبقى تلقائية.',
    );
  } else if (wantsBest && stats.bestHabit) {
    const b = stats.bestHabit;
    parts.push(
      `أقوى عادة عندك «${b.name}»: إنجازها ${percent(b.completion14)} آخر أسبوعين، سلسلتها الحالية ${b.currentStreak} ${streakUnit(b)} وأطول سلسلة وصلتلها ${b.bestStreak} ${streakUnit(b)}. دي العادة اللي تبني عليها الباقي.`,
    );
  } else if (wantsMotivation) {
    const target = stats.topRisk ?? stats.weakestHabit;
    parts.push('طبيعي تيجي أيام تقيلة، والسلسلة مش بتقع عشان يوم وحش، بتقع لما اليوم يبقى اتنين ورا بعض.');
    if (target) {
      parts.push(
        `متفكرش في كل العادات دلوقتي. اعمل «${target.name}» بنسخة مصغّرة جدًا وسجّلها، وبس كده النهاردة يبقى نجاح.`,
      );
    }
  } else if (wantsStreak) {
    const byStreak = [...stats.habits].sort((a, b) => b.currentStreak - a.currentStreak);
    parts.push(
      `سلاسلك الحالية: ${byStreak.map((h) => `«${h.name}» ${h.currentStreak} ${streakUnit(h)}`).join('، ')}.`,
    );
    if (stats.topRisk) {
      parts.push(
        `أكتر سلسلة محتاجة حماية النهاردة «${stats.topRisk.name}» (خطر كسرها ${percent(stats.topRisk.risk)}).`,
      );
    }
  } else if (wantsNewHabit) {
    parts.push(
      'اقتراحات صغيرة تقدر تبدأ بواحدة منها: ٥ دقايق تمدد بعد ما تصحى، أو ترتيب مكتبك قبل النوم، أو صفحة واحدة قراءة قبل الموبايل. اختار واحدة مربوطة بحاجة بتعملها أصلًا، فالصغير اللي بيستمر أحسن من الكبير اللي بيقع بعد أسبوع.',
    );
    if (stats.weakestHabit && stats.weakestHabit.completion14 < 0.6) {
      parts.push(
        `بس خد بالك: «${stats.weakestHabit.name}» لسه إنجازها ${percent(stats.weakestHabit.completion14)}، فالأولى تثبّتها قبل ما تزود عادة جديدة.`,
      );
    }
  } else if (wantsRisk && stats.topRisk) {
    const r = stats.topRisk;
    parts.push(
      `أكتر عادة مهددة النهاردة هي «${r.name}» — احتمال كسر سلسلتها ${percent(r.risk)} (${r.level}). ${r.factors.join(' ')}`,
    );
    parts.push('سجّلها بدري النهاردة ومتستناش لآخر اليوم، ده أسهل وقت السلسلة بتقع فيه.');
  } else if (mentioned && mentionedRisk) {
    parts.push(
      `«${mentioned.name}»: إنجازها ${percent(mentioned.completion14)} آخر أسبوعين، سلسلتها الحالية ${mentioned.currentStreak} ${streakUnit(mentioned)}، و${mentioned.doneToday ? 'متسجلة النهاردة خلاص' : mentioned.goalMetThisWeek ? 'حققت هدف أسبوعها خلاص' : `لسه متسجلتش النهاردة وخطر كسر سلسلتها ${percent(mentionedRisk.risk)}`}.`,
    );
  } else if (text.length === 0) {
    // من غير سؤال: ملخص النهاردة + أهم نصيحة.
    if (stats.doneToday === stats.totalHabits) {
      parts.push(
        `برافو، سجّلت كل عاداتك النهاردة (${stats.totalHabits} من ${stats.totalHabits}). كده سلاسلك كلها في أمان.`,
      );
    } else {
      parts.push(
        `سجّلت ${stats.doneToday} من ${stats.totalHabits} عادات النهاردة (${percent(stats.todayProgress)}).`,
      );
    }
    if (stats.topRisk && stats.topRisk.risk >= 0.35) {
      const r = stats.topRisk;
      parts.push(
        `ركّز على «${r.name}»: احتمال كسر سلسلتها ${percent(r.risk)}. ${r.factors[0] ?? ''}`,
      );
    } else if (stats.bestHabit) {
      parts.push(`ماشي كويس جدًا، خصوصًا في «${stats.bestHabit.name}». حافظ على نفس الإيقاع.`);
    }
  } else {
    // سؤال مش مفهوم: منكررش نفس الملخص، نقول حدودنا ونوجّهه.
    parts.push(
      'أنا شاطر في تحليل أرقام عاداتك، بس سؤالك ده مش واضح لي كفاية عشان أجاوب عليه بدقة.',
    );
    if (stats.topRisk) {
      parts.push(
        `أهم حاجة في بياناتك دلوقتي إن «${stats.topRisk.name}» خطر كسر سلسلتها ${percent(stats.topRisk.risk)} النهاردة.`,
      );
    }
    parts.push(
      'جرّب تسألني عن إنجازك آخر فترة، أو تركز على إيه النهاردة، أو ليه خطر عادة معينة عالي.',
    );
  }

  return parts.join(' ');
}

// موديلات Gemini اتأكد من لوج 20 ديسمبر إنها مش متاحة لحساب العرض
// (404)، فلو واحدة منها مضبوطة في .env متضيّعش وقت المحاولة أصلًا.
const DEAD_GEMINI_MODELS = new Set([
  'gemini-2.5-flash',
  'gemini-2.5-flash-lite',
  'gemini-2.0-flash',
  'gemini-1.5-flash',
]);

// المزودين المضبوطين في البيئة بالترتيب: الأساسي ثم الاحتياطي الاختياري.
// كل مزود: مفتاح + عنوان متوافق مع OpenAI + قائمة موديلات للتجربة.
export function coachProviders(env = process.env) {
  const providers = [];
  if (env.AI_API_KEY) {
    const configured = env.AI_MODEL || 'gemini-flash-latest';
    // الموديل المتحقق منه على حساب العرض الأول دايمًا، عشان موديل غلط
    // في .env ميضيّعش الميزانية في محاولة 404. محاولة أخيرة للموديل
    // الخفيف: أخطاء 503 (ضغط عالي) مؤقتة غالبًا، فإعادة واحدة بعد
    // ثانية ونص ممكن تنجح بدل الوقوع للاحتياطي فورًا.
    const models = [
      ...new Set(
        ['gemini-3.5-flash-lite', 'gemini-flash-latest', configured].filter(
          (model) => !DEAD_GEMINI_MODELS.has(model),
        ),
      ),
    ];
    providers.push({
      name: 'الأساسي',
      apiKey: env.AI_API_KEY,
      url: env.AI_API_URL || 'https://api.openai.com/v1/chat/completions',
      attempts: [...models, 'gemini-3.5-flash-lite'],
      retryLastAttempt: true,
    });
  }
  if (env.AI2_API_KEY) {
    providers.push({
      name: 'الاحتياطي',
      apiKey: env.AI2_API_KEY,
      // الافتراضي Groq (خطة مجانية، واجهة متوافقة مع OpenAI).
      url: env.AI2_API_URL || 'https://api.groq.com/openai/v1/chat/completions',
      attempts: [env.AI2_MODEL || 'openai/gpt-oss-20b'],
      retryLastAttempt: false,
    });
  }
  return providers;
}

async function tryProvider(provider, systemPrompt, message, history, deadline, fetchImpl, retryDelayMs) {
  const startedAt = Date.now();
  for (let attempt = 0; attempt < provider.attempts.length; attempt += 1) {
    const model = provider.attempts[attempt];
    if (provider.retryLastAttempt && attempt === provider.attempts.length - 1 && attempt > 0) {
      await new Promise((resolve) => setTimeout(resolve, retryDelayMs));
    }
    const remaining = deadline - Date.now();
    if (remaining < 1500) break;
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), remaining);
    console.log(`AI coach: trying ${model} (${provider.name})…`);
    try {
      const response = await fetchImpl(provider.url, {
        method: 'POST',
        signal: controller.signal,
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${provider.apiKey}`,
        },
        body: JSON.stringify({
          model,
          temperature: 0.7,
          // المدرب محتاج رد سريع قصير مش تفكير عميق: أقل مستوى تفكير
          // عند Gemini بيقلل زمن الرد جدًا وبيمنع قطع المهلة.
          ...(provider.url.includes('generativelanguage.googleapis.com')
            ? { reasoning_effort: 'minimal' }
            : {}),
          messages: [
            { role: 'system', content: systemPrompt },
            // آخر رسائل المحادثة عشان الرد يبقى متصل بالسياق.
            ...history,
            {
              role: 'user',
              content: message?.trim() || 'اديني نصيحة النهاردة بناء على عاداتي.',
            },
          ],
        }),
      });
      if (!response.ok) {
        const detail = (await response.text().catch(() => '')).slice(0, 200);
        console.warn(`AI coach: model ${model} failed (${response.status}) ${detail}`);
        continue;
      }
      const data = await response.json();
      const reply = data?.choices?.[0]?.message?.content?.trim();
      if (reply) {
        console.log(
          `AI coach: ${model} replied in ${((Date.now() - startedAt) / 1000).toFixed(1)}s`,
        );
        return reply;
      }
    } catch (error) {
      console.warn(`AI coach: model ${model} error ${error?.message ?? error}`);
    } finally {
      clearTimeout(timeout);
    }
  }
  return null;
}

async function aiCoachReply(stats, message, history = [], options = {}) {
  const env = options.env ?? process.env;
  const fetchImpl = options.fetchImpl ?? fetch;
  const retryDelayMs = options.retryDelayMs ?? 1500;
  const providers = coachProviders(env);
  if (providers.length === 0) {
    console.warn('AI coach: AI_API_KEY مش مضبوط في backend/.env — الرد هييجي من المحرك المحلي.');
    return null;
  }

  // بنبعت ملخص أرقام كامل: اتجاه آخر أسبوعين، مخاطر كل عادة وأسبابها،
  // عشان الموديل يجاوب من البيانات فعلًا مش كلام عام.
  const summary = {
    totalHabits: stats.totalHabits,
    doneToday: stats.doneToday,
    satisfiedToday: stats.satisfiedToday,
    todayProgress: stats.todayProgress,
    totalCheckins: stats.totalCheckins,
    completionLast7Days: stats.completion7,
    completionPrevious7Days: stats.previousCompletion7,
    completionLast14Days: stats.completion14,
    bestCurrentStreak: stats.bestCurrentStreak,
    bestHabit: stats.bestHabit,
    weakestHabit: stats.weakestHabit,
    risksToday: stats.risks.map((r) => ({
      name: r.name,
      riskPercent: Math.round(r.risk * 100),
      level: r.level,
      doneToday: r.doneToday,
      weeklyGoal: r.weeklyGoal,
      weekCount: r.weekCount,
      goalMetThisWeek: r.goalMetThisWeek,
      reasons: r.factors,
    })),
    habits: stats.habits,
  };

  const systemPrompt =
    'أنت «مدرب سِلسلة»، مدرب عادات ذكي بيتكلم عربي مصري بسيط ودافئ. ' +
    'جاوب على سؤال المستخدم نفسه مباشرة، واستخدم أرقامه اللي هتوصلك فقط — ممنوع تخترع أي رقم أو معلومة مش موجودة. ' +
    'ردك من جملتين لأربع جمل: ملاحظة محددة من بياناته + خطوة عملية واحدة واضحة لليوم. ' +
    'لو حيّاك بس، رحّب بيه واقترح عليه أسئلة يقدر يسألها. لو محبط، شجّعه من غير مبالغة واديله أصغر خطوة ممكنة. ' +
    'متكررش نفس النصيحة بصيغ مختلفة، ومتستخدمش قوائم طويلة ولا تنسيق ماركداون. ' +
    'خلي بالك: weeklyGoal هو هدف العادة الأسبوعي (٧ = كل يوم)، ولو goalMetThisWeek صح فالعادة محققة هدفها ومش لازم تتسجل النهاردة، وسلسلة العادة المرنة بتتحسب بأسابيع تحقيق الهدف. ' +
    'أي سؤال حر عن عاداته أو يومه أو تحفيزه جاوب عليه بنفس الأسلوب، ولو السؤال بره العادات خالص رد بجملة لطيفة وارجع بيه لعاداته. ' +
    `بيانات المستخدم الحالية: ${JSON.stringify(summary)}`;

  // الأبلكيشن بيستنى الرد ٢٥ ثانية، فميزانية محاولات الـAI كلها
  // ٢٠ ثانية عشان الرد يوصل قبل ما الأبلكيشن يستسلم ويعرض
  // «مش قادر أوصل للسيرفر» رغم إن السيرفر شغال. الميزانية القصيرة
  // (٧ ثواني) كانت بتقطع رد Gemini بمهلة aborted فيقع للمحلي.
  // لو فيه مزود احتياطي، الأساسي بياخد ١٢ ثانية بالكتير والباقي
  // للاحتياطي، عشان الفشل البطيء مياكلش الميزانية كلها.
  const startedAt = Date.now();
  const deadline = startedAt + 20000;
  for (let i = 0; i < providers.length; i += 1) {
    const isLast = i === providers.length - 1;
    const providerDeadline = isLast ? deadline : Math.min(deadline, startedAt + 12000);
    const reply = await tryProvider(
      providers[i], systemPrompt, message, history, providerDeadline, fetchImpl, retryDelayMs,
    );
    if (reply) return reply;
  }
  // كل المزودين فشلوا: المحرك المحلي بيكمل بهدوء.
  return null;
}

export async function coachReply(habits, message = '', today = new Date(), history = [], options = {}) {
  const stats = computeStats(habits, today);
  const aiReply = await aiCoachReply(stats, message, history, options);
  if (aiReply) return { reply: aiReply, source: 'llm', insights: stats };
  return { reply: localCoachReply(stats, message), source: 'local', insights: stats };
}
