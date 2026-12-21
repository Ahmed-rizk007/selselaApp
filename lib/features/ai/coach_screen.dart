import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/risk_engine.dart';
import '../../data/models/habit.dart';
import '../../data/services/api_client.dart';
import '../../state/auth_store.dart';
import '../../state/habit_store.dart';

class _ChatMessage {
  const _ChatMessage({required this.text, required this.isUser, this.source});

  final String text;
  final bool isUser;

  /// مصدر رد المدرب: `llm` من خدمة ذكاء اصطناعي عبر السيرفر،
  /// أو `local` تحليل قواعد على الجهاز/السيرفر.
  final String? source;
}

/// شاشة المدرب الذكي: ملخص خطر كسر السلاسل + محادثة نصائح.
///
/// الرد بييجي من الباك إند (`POST /ai/coach`)، ولو الشبكة أو
/// السيرفر واقعين بنولّد نصيحة محلية من إحصائيات العادات عشان
/// الشاشة تفضل مفيدة أوفلاين — وبنقول للمستخدم إنها محلية.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  final ApiClient _api = ApiClient();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = <_ChatMessage>[
    const _ChatMessage(
      text:
          'أهلًا بيك في المدرب الذكي. أنا بحلّل سلاسلك ونسبة التزامك '
          'وخطر كسر كل سلسلة، واسألني عن أي عادة عايز تحسّنها.',
      isUser: false,
      source: 'local',
    ),
  ];
  bool _sending = false;

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final String message = _inputController.text.trim();
    if (message.isEmpty || _sending) return;
    final AuthStore auth = context.read<AuthStore>();
    final HabitStore store = context.read<HabitStore>();

    setState(() {
      _messages.add(_ChatMessage(text: message, isUser: true));
      _sending = true;
    });
    _inputController.clear();
    _scrollToBottom();

    String reply;
    String source;
    try {
      // زامِن الأول عشان المدرب على السيرفر يشوف تسجيلات النهاردة
      // اللي لسه اتعملت على الجهاز، مش حالة آخر مزامنة قديمة.
      await store.syncNow();
      // آخر رسائل المحادثة عشان الرد يبقى متصل بالسياق.
      final List<Map<String, String>> history = _messages
          .skip(1) // رسالة الترحيب الثابتة مش جزء من المحادثة
          .take(_messages.length - 2)
          .map(
            (_ChatMessage m) => <String, String>{
              'role': m.isUser ? 'user' : 'assistant',
              'text': m.text,
            },
          )
          .toList();
      final Map<String, dynamic> data = await _api.post(
        '/ai/coach',
        token: auth.token,
        body: <String, dynamic>{'message': message, 'history': history},
      );
      final Object? rawReply = data['reply'];
      if (rawReply is! String || rawReply.isEmpty) {
        throw const ApiException('رد المدرب فاضي.');
      }
      reply = rawReply;
      source = data['source']?.toString() ?? 'local';
    } catch (_) {
      reply = _localAdvice(store);
      source = 'local';
    }

    if (!mounted) return;
    setState(() {
      _messages.add(_ChatMessage(text: reply, isUser: false, source: source));
      _sending = false;
    });
    _scrollToBottom();
  }

  /// نصيحة احتياطية من أرقام المستخدم نفسه، من غير شبكة.
  String _localAdvice(HabitStore store) {
    final List<Habit> habits = store.habits;
    if (habits.isEmpty) {
      return 'مش قادر أوصل للسيرفر دلوقتي، ولسه معندكش عادات أقدر أحلّلها. '
          'ضيف عادة واحدة بسيطة وسجّلها النهاردة، وأنا أتابع معاك من بكره.';
    }
    final List<HabitRisk> risks = RiskEngine.evaluateAll(habits);
    final HabitRisk top = risks.first;
    final StringBuffer buffer = StringBuffer(
      'مش قادر أوصل للسيرفر دلوقتي، فدي نصيحة من تحليل بياناتك على الجهاز:\n',
    );
    buffer.writeln(
      'سجّلت النهاردة ${store.doneTodayCount} من ${store.habitCount} عادات، '
      'وأطول سلسلة عندك ${store.bestStreak} أيام.',
    );
    if (top.satisfiedToday) {
      buffer.writeln(
        'عاداتك المهمة متسجلة أو محققة هدف أسبوعها، وأعلى خطر متبقي '
        '«${top.name}» بنسبة ${top.riskPercent}% بس. يومك في أمان.',
      );
    } else {
      buffer.writeln(
        'أكتر عادة مهددة النهاردة «${top.name}»: خطر كسر سلسلتها '
        '${top.riskPercent}% (${top.level}).',
      );
      for (final String factor in top.factors) {
        buffer.writeln('• $factor');
      }
      buffer.write(
        'ابدأ بيها دلوقتي ولو بنسخة مصغّرة، تسجيل اليوم أهم من كماله.',
      );
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final HabitStore store = context.watch<HabitStore>();
    final List<HabitRisk> risks = RiskEngine.evaluateAll(store.habits);

    return Scaffold(
      appBar: AppBar(title: const Text('المدرب الذكي')),
      body: Column(
        children: <Widget>[
          if (risks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: AppTheme.cardDecoration(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.psychology_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'خطر كسر السلاسل النهاردة',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final HabitRisk risk in risks.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                risk.name,
                                style: theme.textTheme.bodyMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _RiskChip(risk: risk),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (BuildContext context, int index) {
                if (index >= _messages.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  );
                }
                return _MessageBubble(message: _messages[index]);
              },
            ),
          ),
          if (!_sending)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Row(
                children: <Widget>[
                  for (final String suggestion in const <String>[
                    'إيه اللي أنجزته النهاردة؟',
                    'تنصحني بإيه؟',
                    'ليه خطر التمرين عالي؟',
                    'أنا محبط، شجعني',
                  ])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ActionChip(
                        label: Text(suggestion),
                        onPressed: () {
                          _inputController.text = suggestion;
                          _send();
                        },
                      ),
                    ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'اسأل المدرب عن عاداتك…',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(54, 54),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: _sending ? null : _send,
                    child: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskChip extends StatelessWidget {
  const _RiskChip({required this.risk});

  final HabitRisk risk;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = risk.satisfiedToday
        ? AppTheme.riskLow
        : risk.risk >= 0.6
        ? AppTheme.riskHigh
        : risk.risk >= 0.35
        ? AppTheme.riskMedium
        : AppTheme.riskLow;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        risk.doneToday
            ? 'متسجلة ✓'
            : risk.goalMetThisWeek
            ? 'هدف الأسبوع ✓'
            : '${risk.riskPercent}% · ${risk.level}',
        style: theme.textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isUser = message.isUser;

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width > 700
              ? 560
              : MediaQuery.sizeOf(context).width * 0.82,
        ),
        decoration: BoxDecoration(
          color: isUser ? scheme.primary : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              message.text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isUser ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
            if (!isUser && message.source != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                message.source == 'llm'
                    ? 'مدرب ذكي عبر السيرفر'
                    : 'تحليل من بياناتك',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
