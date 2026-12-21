// المدرب المحلي لازم يفهم نية السؤال، مش يرد بنفس الملخص على كل حاجة.
import assert from 'node:assert/strict';
import test from 'node:test';

import { computeStats, localCoachReply } from '../src/coach.js';
import { addDays, dayKey } from '../src/risk.js';

const TODAY = new Date('2026-12-20T12:00:00');

// نفس أنماط بيانات العرض: قراءة منتظمة ومتسجلة، تمرين متقطع ولسه.
function demoHabits() {
  const make = (id, name, missedOffsets) => ({
    id,
    name,
    createdAt: addDays(TODAY, -21).toISOString(),
    doneDays: Array.from({ length: 21 }, (_, offset) => offset)
      .filter((offset) => !missedOffsets.includes(offset))
      .map((offset) => dayKey(addDays(TODAY, -offset))),
  });
  return [
    make('demo-reading', 'قراءة ٣٠ صفحة', [17, 9]),
    make('demo-water', 'ماء ٢ لتر', [0, 1, 6, 7, 13, 14, 20]),
    make('demo-exercise', 'تمرين ٢٠ دقيقة', [0, 1, 2, 3, 5, 7, 9, 11, 14, 16, 18, 20]),
    make('demo-meditation', 'تأمل ١٠ دقايق', [0, 8, 16]),
  ];
}

test('سؤال الإنجاز وسؤال التركيز بياخدوا ردين مختلفين من البيانات', () => {
  const stats = computeStats(demoHabits(), TODAY);

  const progress = localCoachReply(stats, 'كلمني عن انجازي اخر فتره واخد بالي من ايه');
  const focus = localCoachReply(stats, 'ايه اللي اركز عليه');

  assert.notEqual(progress, focus);
  // رد الإنجاز: اتجاه آخر أسبوع مقابل اللي قبله + أقوى وأضعف عادة.
  assert.match(progress, /آخر ٧ أيام/);
  assert.match(progress, /قراءة ٣٠ صفحة/);
  assert.match(progress, /تمرين ٢٠ دقيقة/);
  // رد التركيز: أولوية مرتبة بالخطر، التمرين الأول.
  assert.match(focus, /ركّز الأول على «تمرين ٢٠ دقيقة»/);
  assert.match(focus, /بعدها بالترتيب/);
});

test('المدرب بيفهم عادة بعينها وسبب خطرها ومرادفاتها', () => {
  const stats = computeStats(demoHabits(), TODAY);

  const why = localCoachReply(stats, 'ليه خطر التمرين عالي؟');
  assert.match(why, /تمرين ٢٠ دقيقة/);
  assert.match(why, /نسبة إنجازك في آخر ١٤ يوم|نسبة إنجازك في آخر 14 يوم/);

  const synonym = localCoachReply(stats, 'عامل ايه في الجيم؟');
  assert.match(synonym, /تمرين ٢٠ دقيقة/);
});

test('سؤال مش مفهوم مبياخدش نفس الملخص الافتراضي', () => {
  const stats = computeStats(demoHabits(), TODAY);
  const unknown = localCoachReply(stats, 'ايه رايك في الطقس بكره');
  const summary = localCoachReply(stats, '');
  assert.notEqual(unknown, summary);
  assert.match(unknown, /مش واضح لي/);
});

test('التحية لوحدها ترحيب وأمثلة، مش رسالة عدم فهم', () => {
  const stats = computeStats(demoHabits(), TODAY);
  const reply = localCoachReply(stats, 'السلام عليكم');
  assert.match(reply, /أهلًا بيك/);
  assert.doesNotMatch(reply, /مش واضح لي/);
});

test('ازيك تحية ترحيب، مش رسالة عدم فهم', () => {
  const stats = computeStats(demoHabits(), TODAY);
  const reply = localCoachReply(stats, 'ازيك');
  assert.match(reply, /أهلًا بيك/);
  assert.doesNotMatch(reply, /مش واضح لي/);
});

test('تنصحني بإيه نية تركيز وأولوية', () => {
  const stats = computeStats(demoHabits(), TODAY);
  const reply = localCoachReply(stats, 'تنصحني ب ايه');
  assert.match(reply, /ركّز الأول على «تمرين ٢٠ دقيقة»/);
  assert.doesNotMatch(reply, /مش واضح لي/);
});

test('سؤال إضافة عادات لليوم نية عادة جديدة', () => {
  const stats = computeStats(demoHabits(), TODAY);
  const reply = localCoachReply(stats, 'ايه العادات اللي ممكن اضيفها ل يومي تحسن منه');
  assert.match(reply, /اقتراحات صغيرة/);
  assert.match(reply, /تمرين ٢٠ دقيقة/);
  assert.doesNotMatch(reply, /مش واضح لي/);
});

test('ايه الاسوء نية أضعف عادة', () => {
  const stats = computeStats(demoHabits(), TODAY);
  const reply = localCoachReply(stats, 'ايه الاسوء');
  assert.match(reply, /أضعف عادة عندك «تمرين ٢٠ دقيقة»/);
  assert.doesNotMatch(reply, /مش واضح لي/);
});

test('تعادل الإنجاز بين قراءة وتأمل بيتحسم بالسلسلة الأطول', () => {
  const stats = computeStats(demoHabits(), TODAY);
  assert.equal(stats.bestHabit.name, 'قراءة ٣٠ صفحة');
  const reply = localCoachReply(stats, 'ايه احسن عاده التزم بيها');
  assert.match(reply, /قراءة ٣٠ صفحة/);
});

test('ايه اللي أنجزته النهاردة نية إنجاز اليوم', () => {
  const stats = computeStats(demoHabits(), TODAY);
  const reply = localCoachReply(stats, 'ايه اللي أنجزته النهاردة');
  assert.match(reply, /النهاردة سجّلت 1 من 4/);
  assert.match(reply, /قراءة ٣٠ صفحة/);
  assert.doesNotMatch(reply, /مش واضح لي/);
});

// --- المزود الاحتياطي (AI2) — كلها fetch وهمي، مفيش شبكة حقيقية ---

const okReply = (text) => ({
  ok: true,
  status: 200,
  json: async () => ({ choices: [{ message: { content: text } }] }),
  text: async () => '',
});
const failReply = (status) => ({
  ok: false,
  status,
  json: async () => ({}),
  text: async () => 'error',
});

test('الأساسي يفشل بحصة خلصانة فالاحتياطي يرد', async () => {
  const { coachReply } = await import('../src/coach.js');
  const calls = [];
  const fetchImpl = async (url) => {
    calls.push(url);
    return url.includes('generativelanguage') ? failReply(429) : okReply('رد الاحتياطي');
  };
  const result = await coachReply(demoHabits(), 'تنصحني بإيه؟', TODAY, [], {
    env: {
      AI_API_KEY: 'test-primary',
      AI_API_URL: 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions',
      AI2_API_KEY: 'test-secondary',
    },
    fetchImpl,
    retryDelayMs: 0,
  });
  assert.equal(result.source, 'llm');
  assert.equal(result.reply, 'رد الاحتياطي');
  assert.ok(calls.some((u) => u.includes('api.groq.com')));
});

test('المزودين الاتنين يفشلوا فيقع للمحرك المحلي', async () => {
  const { coachReply } = await import('../src/coach.js');
  const result = await coachReply(demoHabits(), 'تنصحني بإيه؟', TODAY, [], {
    env: { AI_API_KEY: 'test-primary', AI2_API_KEY: 'test-secondary' },
    fetchImpl: async () => failReply(503),
    retryDelayMs: 0,
  });
  assert.equal(result.source, 'local');
  assert.match(result.reply, /ركّز الأول على «تمرين ٢٠ دقيقة»/);
});

test('من غير AI2 السلوك زي ما هو: مزود واحد بس', async () => {
  const { coachProviders } = await import('../src/coach.js');
  assert.equal(coachProviders({ AI_API_KEY: 'x' }).length, 1);
  assert.equal(coachProviders({}).length, 0);
  const both = coachProviders({ AI_API_KEY: 'x', AI2_API_KEY: 'y' });
  assert.equal(both.length, 2);
  assert.match(both[1].url, /api\.groq\.com/);
});

test('الاحتياطي لوحده من غير أساسي بيشتغل', async () => {
  const { coachReply } = await import('../src/coach.js');
  const result = await coachReply(demoHabits(), 'ازيك', TODAY, [], {
    env: { AI2_API_KEY: 'test-secondary' },
    fetchImpl: async () => okReply('أهلًا من الاحتياطي'),
    retryDelayMs: 0,
  });
  assert.equal(result.source, 'llm');
  assert.equal(result.reply, 'أهلًا من الاحتياطي');
});

test('هدف أسبوعي مرن: المتحقق مش في خطر والإنجاز مقاس على الهدف', () => {
  // النهاردة الأحد ٢٠ ديسمبر، الأسبوع بدأ السبت ١٩.
  const habits = [
    {
      id: 'gym',
      name: 'تمرين ٢٠ دقيقة',
      weeklyGoal: 2,
      createdAt: addDays(TODAY, -28).toISOString(),
      // مسجل السبت ١٩ (الأسبوع الحالي) ومرتين الأسبوع اللي فات.
      doneDays: [dayKey(addDays(TODAY, -1)), dayKey(addDays(TODAY, -8)), dayKey(addDays(TODAY, -9))],
    },
  ];
  // هدف ٢ ومسجل مرة واحدة الأسبوع ده: لسه ما اتحققش.
  let stats = computeStats(habits, TODAY);
  assert.equal(stats.habits[0].goalMetThisWeek, false);
  assert.equal(stats.habits[0].weekCount, 1);

  // بهدف مرة واحدة، تسجيل السبت بيحقق هدف الأسبوع كله.
  habits[0].weeklyGoal = 1;
  stats = computeStats(habits, TODAY);
  assert.equal(stats.habits[0].goalMetThisWeek, true);
  assert.equal(stats.satisfiedToday, 1);
  assert.equal(stats.topRisk, null);
  assert.equal(stats.remainingRisks.length, 0);
  const reply = localCoachReply(stats, 'ايه اللي أنجزته النهاردة');
  assert.match(reply, /حققت هدف أسبوعها/);
  assert.doesNotMatch(reply, /اللي لسه فاضل/);

  // إنجاز آخر ٧ أيام مقاس على الهدف: تسجيلين وهدف ٢ = ١٠٠٪.
  habits[0].weeklyGoal = 2;
  habits[0].doneDays = [dayKey(addDays(TODAY, -2)), dayKey(addDays(TODAY, -4))];
  stats = computeStats(habits, TODAY);
  assert.equal(stats.habits[0].completion7, 1);
});
