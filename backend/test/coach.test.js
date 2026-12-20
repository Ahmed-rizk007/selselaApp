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
