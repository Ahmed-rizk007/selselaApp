// المدرب الذكي: بيحوّل أرقام المستخدم لنصيحة عربية مفهومة.
//
// مسارين:
//  ١) لو فيه مفتاح AI في البيئة (AI_API_KEY)، بنبعت الإحصائيات
//     لنموذج لغوي عبر API متوافقة مع OpenAI، والمفتاح عايش على
//     السيرفر بس — عمره ما يوصل للتطبيق.
//  ٢) لو مفيش مفتاح أو الخدمة وقعت، محرك محلي بيولّد النصيحة
//     من نفس الإحصائيات بقواعد واضحة، فالميزة شغالة دايمًا
//     حتى من غير إنترنت (مهم وقت العرض).
import { addDays, allRisks, bestStreak, currentStreak, dayKey } from './risk.js';

export function computeStats(habits, today = new Date()) {
  const risks = allRisks(habits, today);
  const todayKey = dayKey(today);
  const doneToday = habits.filter((h) => h.doneDays.includes(todayKey)).length;

  const perHabit = habits.map((habit) => {
    const done = new Set(habit.doneDays);
    let eligible = 0;
    let doneCount = 0;
    for (let i = 1; i <= 14; i += 1) {
      eligible += 1;
      if (done.has(dayKey(addDays(today, -i)))) doneCount += 1;
    }
    return {
      id: habit.id,
      name: habit.name,
      completion14: eligible === 0 ? 0 : Math.round((doneCount / eligible) * 100) / 100,
      currentStreak: currentStreak(done, today),
      bestStreak: bestStreak(habit.doneDays),
      totalCheckins: habit.doneDays.length,
      doneToday: done.has(todayKey),
    };
  });

  const byCompletion = [...perHabit].sort((a, b) => b.completion14 - a.completion14);
  const totalCheckins = perHabit.reduce((sum, h) => sum + h.totalCheckins, 0);

  return {
    totalHabits: habits.length,
    doneToday,
    todayProgress: habits.length === 0 ? 0 : Math.round((doneToday / habits.length) * 100) / 100,
    totalCheckins,
    bestCurrentStreak: perHabit.reduce((max, h) => Math.max(max, h.currentStreak), 0),
    bestHabit: byCompletion[0] ?? null,
    weakestHabit: byCompletion.length > 1 ? byCompletion[byCompletion.length - 1] : null,
    topRisk: risks.find((r) => !r.doneToday) ?? null,
    risks,
    habits: perHabit,
  };
}

function percent(value) {
  return `${Math.round(value * 100)}٪`;
}

// المحرك المحلي: نصيحة مبنية على أرقام المستخدم الفعلية،
// وبيفهم نية بسيطة من رسالة المستخدم لو بعت واحدة.
export function localCoachReply(stats, message = '') {
  const text = String(message ?? '').trim();

  if (stats.totalHabits === 0) {
    return 'لسه معندكش عادات متسجلة. ابدأ بعادة واحدة صغيرة تقدر تعملها كل يوم، زي قراءة ١٠ دقايق، والسلسلة هتكبر لوحدها.';
  }

  const wantsRisk = /خطر|سلسلة|هتقع|اكسر|أكسر/.test(text);
  const wantsStats = /إحصائ|احصائ|تقدم|عامل|أخبار|اخبار|نسبة/.test(text);
  const wantsNewHabit = /عادة جديدة|اقترح|أبدأ|ابدا/.test(text);
  const isGreeting = /سلام|أهلا|اهلا|هاي|صباح|مساء/.test(text) && text.length < 30;

  const parts = [];
  if (isGreeting) parts.push('أهلًا بيك!');

  if (wantsNewHabit) {
    parts.push(
      'اقتراحي: اختار عادة صغيرة مربوطة بحاجة بتعملها أصلًا، زي ٥ دقايق تمدد بعد ما تصحى. الصغير اللي بيستمر أحسن من الكبير اللي بيقع بعد أسبوع.',
    );
  } else if (wantsRisk && stats.topRisk) {
    const r = stats.topRisk;
    parts.push(
      `أكتر عادة مهددة النهاردة هي «${r.name}» — احتمال كسر سلسلتها ${percent(r.risk)} (${r.level}). ${r.factors.join(' ')}`,
    );
    parts.push('سجّلها بدري النهاردة ومتستناش لآخر اليوم، ده أسهل وقت السلسلة بتقع فيه.');
  } else if (wantsStats) {
    parts.push(
      `عندك ${stats.totalHabits} عادات، سجّلت ${stats.doneToday} منها النهاردة (${percent(stats.todayProgress)})، وإجمالي تسجيلاتك ${stats.totalCheckins} يوم.`,
    );
    if (stats.bestHabit) {
      parts.push(
        `أقوى عادة عندك «${stats.bestHabit.name}» بنسبة إنجاز ${percent(stats.bestHabit.completion14)} في آخر أسبوعين وسلسلة حالية ${stats.bestHabit.currentStreak} يوم.`,
      );
    }
  } else {
    // الرد الافتراضي: ملخص النهاردة + أهم نصيحة.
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
    } else if (stats.weakestHabit && stats.weakestHabit.completion14 < 0.6) {
      parts.push(
        `أضعف عادة عندك «${stats.weakestHabit.name}» (${percent(stats.weakestHabit.completion14)} آخر أسبوعين). جرّب تصغّرها شوية أو تربطها بوقت ثابت، الاستمرارية أهم من الحجم.`,
      );
    } else if (stats.bestHabit) {
      parts.push(
        `ماشي كويس جدًا، خصوصًا في «${stats.bestHabit.name}». حافظ على نفس الإيقاع.`,
      );
    }
  }

  return parts.join(' ');
}

async function aiCoachReply(stats, message) {
  const apiKey = process.env.AI_API_KEY;
  if (!apiKey) return null;
  const url = process.env.AI_API_URL || 'https://api.openai.com/v1/chat/completions';
  const model = process.env.AI_MODEL || 'gpt-4o-mini';

  // بنبعت ملخص أرقام بس، مش بيانات خام زيادة عن اللزوم.
  const summary = {
    totalHabits: stats.totalHabits,
    doneToday: stats.doneToday,
    todayProgress: stats.todayProgress,
    totalCheckins: stats.totalCheckins,
    bestCurrentStreak: stats.bestCurrentStreak,
    bestHabit: stats.bestHabit,
    weakestHabit: stats.weakestHabit,
    topRisk: stats.topRisk,
    habits: stats.habits,
  };

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 15000);
  try {
    const response = await fetch(url, {
      method: 'POST',
      signal: controller.signal,
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model,
        temperature: 0.7,
        messages: [
          {
            role: 'system',
            content:
              'أنت «مدرب سِلسلة»، مدرب عادات ذكي بيتكلم عربي بسيط ومشجع. ' +
              'استخدم أرقام المستخدم اللي هتوصلك فقط ولا تخترع أرقامًا. ' +
              'ردك قصير وعملي: ملاحظة من البيانات + خطوة واحدة واضحة لليوم. ' +
              `إحصائيات المستخدم: ${JSON.stringify(summary)}`,
          },
          {
            role: 'user',
            content: message?.trim() || 'اديني نصيحة النهاردة بناء على عاداتي.',
          },
        ],
      }),
    });
    if (!response.ok) return null;
    const data = await response.json();
    const reply = data?.choices?.[0]?.message?.content?.trim();
    return reply || null;
  } catch {
    // أي فشل (شبكة، مهلة، خدمة) يرجعنا للمحرك المحلي بهدوء.
    return null;
  } finally {
    clearTimeout(timeout);
  }
}

export async function coachReply(habits, message = '', today = new Date()) {
  const stats = computeStats(habits, today);
  const aiReply = await aiCoachReply(stats, message);
  if (aiReply) return { reply: aiReply, source: 'ai', insights: stats };
  return { reply: localCoachReply(stats, message), source: 'local', insights: stats };
}
