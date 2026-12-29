import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/data/local_bank_exporter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../widgets/status_tag.dart';
import '../quiz_play_controller.dart';

class QuizQuestionView extends StatefulWidget {
  const QuizQuestionView({
    super.key,
    required this.colors,
    required this.controller,
  });

  final AppThemeColors colors;
  final QuizPlayController controller;

  @override
  State<QuizQuestionView> createState() => _QuizQuestionViewState();
}

class _QuizQuestionViewState extends State<QuizQuestionView> {
  final _textCtrl = TextEditingController();
  int _lastSyncedIdx = -1;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _syncTextController(int qIndex, dynamic rawVal) {
    if (_lastSyncedIdx != qIndex) {
      _lastSyncedIdx = qIndex;
      _textCtrl.text = rawVal is String ? rawVal : '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final controller = widget.controller;
    final qs = controller.quiz.questions;
    final q = qs[controller.qIndex];
    final currentAns = controller.answers[controller.qIndex];
    final selected = currentAns is int ? currentAns : null;
    final progress = (controller.qIndex + 1) / qs.length;

    if (q.type == 'fill' || q.type == 'written') {
      _syncTextController(controller.qIndex, currentAns);
    } else {
      _lastSyncedIdx = controller.qIndex;
    }

    final typeBadge = switch (q.type) {
      'tf' => 'صح / خطأ',
      'fill' => 'ملء الفراغ',
      'written' => 'مقالي',
      _ => 'اختيار من متعدد',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    StatusTag(
                      'السؤال ${controller.qIndex + 1} من ${qs.length}',
                    ),
                    StatusTag(
                      'أجبت ${controller.answeredCount}/${qs.length}',
                      tone: TagTone.primary,
                    ),
                    StatusTag(
                      '⏱ ${Formatters.formatClock(controller.remainingSec * 1000)}',
                      tone: controller.remainingSec < 60
                          ? TagTone.red
                          : TagTone.green,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: colors.primarySoft,
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    StatusTag('${q.points} نقطة', tone: TagTone.primary),
                    const SizedBox(width: 6),
                    StatusTag(typeBadge, tone: TagTone.orange),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  q.text,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 14),
                if (q.type == 'fill' || q.type == 'written') ...[
                  Builder(
                    builder: (_) {
                      final isCalc = LocalBankExporter.isCalculationQuestion(
                        controller.quiz.subject,
                        q.text,
                        q.modelAnswer,
                      );
                      return TextField(
                        controller: _textCtrl,
                        maxLines: q.type == 'written' ? 4 : 1,
                        onChanged: controller.setTextAnswer,
                        decoration: InputDecoration(
                          labelText: isCalc
                              ? 'اكتب الناتج النهائي فقط…'
                              : (q.type == 'fill'
                                    ? 'اكتب الكلمة أو العبارة المناسبة…'
                                    : 'اكتب إجابتك هنا بوضوح…'),
                          helperText: isCalc
                              ? 'في المسائل الرياضية والحسابية يكفي كتابة الناتج النهائي فقط — وسيظهر الحل الكامل بعد التسليم.'
                              : 'سيُصحَّح جوابك وتظهر الإجابة النموذجية الكاملة بعد التسليم.',
                          helperMaxLines: 2,
                          alignLabelWithHint: true,
                        ),
                      );
                    },
                  ),
                ] else if (q.type == 'tf')
                  Row(
                    children: [
                      for (int i = 0; i < 2; i++) ...[
                        if (i == 1) const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () => controller.selectAnswer(i),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color: selected == i
                                    ? colors.primarySoft
                                    : colors.bg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected == i
                                      ? colors.primary
                                      : colors.border,
                                  width: selected == i ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    i == 0
                                        ? Icons.check_circle_outline_rounded
                                        : Icons.cancel_outlined,
                                    color: selected == i
                                        ? colors.primary
                                        : colors.muted,
                                    size: 28,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    i < q.options.length
                                        ? q.options[i]
                                        : (i == 0 ? 'صح' : 'خطأ'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: colors.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                else
                  for (int i = 0; i < q.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: InkWell(
                        onTap: () => controller.selectAnswer(i),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: selected == i
                                ? colors.primarySoft
                                : colors.bg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected == i
                                  ? colors.primary
                                  : colors.border,
                              width: selected == i ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: selected == i
                                      ? colors.primary
                                      : colors.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected == i
                                        ? colors.primary
                                        : colors.border,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    const ['أ', 'ب', 'ج', 'د', 'هـ', 'و'][i < 6
                                        ? i
                                        : 5],
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                      color: selected == i
                                          ? colors.onPrimary
                                          : colors.muted,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  q.options[i],
                                  style: TextStyle(
                                    fontWeight: selected == i
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: colors.text,
                                  ),
                                ),
                              ),
                              if (selected == i)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: colors.primary,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (controller.qIndex > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: controller.prevQuestion,
                  child: const Text('السابق'),
                ),
              ),
            if (controller.qIndex > 0) const SizedBox(width: 10),
            Expanded(
              child: controller.qIndex < qs.length - 1
                  ? ElevatedButton(
                      onPressed: controller.nextQuestion,
                      child: const Text('التالي'),
                    )
                  : ElevatedButton(
                      onPressed: controller.submitting
                          ? null
                          : controller.submitQuiz,
                      child: Text(
                        controller.submitting
                            ? 'جارٍ الإرسال…'
                            : 'إنهاء وتسليم النقاط',
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

Widget _resultLine(
  IconData icon,
  Color color,
  String text, {
  double size = 17,
  bool centered = false,
  String? status,
}) {
  return Row(
    mainAxisAlignment: centered
        ? MainAxisAlignment.center
        : MainAxisAlignment.start,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, size: size + 3, color: color, semanticLabel: status),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          text,
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

class QuizResultView extends StatelessWidget {
  const QuizResultView({
    super.key,
    required this.colors,
    required this.controller,
    required this.myCode,
  });

  final AppThemeColors colors;
  final QuizPlayController controller;
  final String myCode;

  @override
  Widget build(BuildContext context) {
    final ch = controller.challengeResult;
    if (controller.challengeId != null && ch != null) {
      final myLow = myCode.toLowerCase();
      final bothDone = ch.fromScore != null && ch.toScore != null;
      final isForfeited = ch.status == 'forfeited' && ch.winnerCode.isNotEmpty;
      final isEnded = ch.winnerCode.isNotEmpty || bothDone;
      final won = isEnded && ch.winnerCode.toLowerCase() == myLow;
      final draw = isEnded && ch.winnerCode == 'DRAW';

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text(
                    !isEnded
                        ? 'تم تسجيل نتيجتك!'
                        : (won
                              ? (isForfeited
                                    ? 'مبروك! فزت بالانسحاب'
                                    : 'مبروك! فزت بالتحدي')
                              : (draw
                                    ? 'تعادل!'
                                    : (isForfeited
                                          ? 'انتهت الجولة بالانسحاب'
                                          : 'حظاً أوفر في المرة القادمة'))),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _PlayerBox(
                          name: ch.fromName,
                          score: ch.fromScore,
                          timeSec: ch.fromTime,
                          colors: colors,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'VS',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _PlayerBox(
                          name: ch.toName,
                          score: ch.toScore,
                          timeSec: ch.toTime,
                          colors: colors,
                        ),
                      ),
                    ],
                  ),
                  if (!isEnded) ...[
                    const SizedBox(height: 12),
                    Text(
                      'بانتظار إكمال المنافس للتحدي (يتحدث تلقائياً)…',
                      style: TextStyle(color: colors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: controller.refreshChallengeResult,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('تحديث النتيجة الآن'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          ..._buildReviewWidgets(colors, controller),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: controller.loadLeaderboard,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _resultLine(
                    Icons.emoji_events_outlined,
                    colors.gold,
                    'نتيجتك في المسابقة',
                    size: 18,
                    centered: true,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${controller.finalScore} / ${controller.quiz.maxPoints} نقطة',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'كلما جمعت نقاطاً أكثر تتصدر قائمة الفائزين!',
                    style: TextStyle(color: colors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      final myId = myCode.toUpperCase();
                      Share.share(
                        '🏆 حققت ${controller.finalScore} / ${controller.quiz.maxPoints} نقطة في «${controller.quiz.title}» على منصة امتحاناتي!\nتحداني الآن باستخدام الايدي الخاص بي: $myId',
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('مشاركة نتيجتي وتحدي الأصدقاء'),
                  ),
                ],
              ),
            ),
          ),
          ..._buildReviewWidgets(colors, controller),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _resultLine(
                    Icons.leaderboard_outlined,
                    colors.primary,
                    'قائمة الفائزين والمتصدرين',
                  ),
                  const SizedBox(height: 10),
                  if (controller.loadingBoard)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (controller.leaderboard.isEmpty)
                    Text(
                      'لا توجد مشاركات بعد',
                      style: TextStyle(color: colors.muted),
                    )
                  else
                    ...controller.leaderboard.map((row) {
                      final medal = switch (row.rank) {
                        1 => colors.gold,
                        2 => colors.muted,
                        3 => colors.warn,
                        _ => colors.text,
                      };
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: row.me ? colors.primarySoft : colors.bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: row.me ? colors.primary : colors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              '${row.rank}',
                              semanticsLabel: 'المرتبة ${row.rank}',
                              style: TextStyle(
                                color: medal,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    row.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'الزمن: ${row.timeSec} ثانية',
                                    style: TextStyle(
                                      color: colors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (row.me)
                              const Padding(
                                padding: EdgeInsetsDirectional.only(end: 6),
                                child: StatusTag('أنت', tone: TagTone.green),
                              ),
                            StatusTag(
                              '${row.score} نقطة',
                              tone: TagTone.orange,
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<Widget> _buildReviewWidgets(
  AppThemeColors colors,
  QuizPlayController controller,
) {
  final qs = controller.quiz.questions;
  final review = controller.review;
  if (review.isEmpty || qs.isEmpty) return const [];
  return [
    Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _resultLine(
              Icons.fact_check_outlined,
              colors.primary,
              'مراجعة إجاباتك',
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < qs.length && i < review.length; i++)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: review[i].ok
                        ? Colors.green
                        : (review[i].half ? Colors.orange : Colors.red),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _resultLine(
                      review[i].ok
                          ? Icons.check_circle_outline_rounded
                          : review[i].half
                          ? Icons.contrast_rounded
                          : Icons.cancel_outlined,
                      review[i].ok
                          ? colors.ok
                          : review[i].half
                          ? colors.warn
                          : colors.danger,
                      '${i + 1}. ${qs[i].text}',
                      size: 14,
                      status: review[i].ok
                          ? 'صحيحة'
                          : review[i].half
                          ? 'صحيحة جزئياً'
                          : 'خاطئة',
                    ),
                    if (!review[i].ok &&
                        i < controller.answers.length &&
                        controller.answers[i] != null) ...[
                      if (controller.answers[i] is int &&
                          (controller.answers[i] as int) >= 0 &&
                          (controller.answers[i] as int) < qs[i].options.length)
                        Text(
                          'إجابتك: ${qs[i].options[controller.answers[i] as int]}',
                          style: TextStyle(color: colors.muted, fontSize: 13),
                        )
                      else if (controller.answers[i] is String &&
                          (controller.answers[i] as String).trim().isNotEmpty)
                        Text(
                          'إجابتك: ${controller.answers[i]}',
                          style: TextStyle(color: colors.muted, fontSize: 13),
                        ),
                    ],
                    if (review[i].modelAnswer.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: SelectableText(
                          'الحل الكامل والنموذجي:\n${review[i].modelAnswer}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.5,
                          ),
                        ),
                      )
                    else if (review[i].correctIndex >= 0 &&
                        review[i].correctIndex < qs[i].options.length)
                      Text(
                        'الصحيحة: ${qs[i].options[review[i].correctIndex]}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (review[i].explanation.isNotEmpty &&
                        review[i].explanation.trim() !=
                            review[i].modelAnswer.trim())
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: SelectableText(
                          review[i].explanation,
                          style: TextStyle(
                            color: colors.muted,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  ];
}

class _PlayerBox extends StatelessWidget {
  const _PlayerBox({
    required this.name,
    required this.score,
    required this.timeSec,
    required this.colors,
  });

  final String name;
  final int? score;
  final int? timeSec;
  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            score != null ? '$score نقطة' : 'بانتظار اللعب',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: score != null ? colors.primary : colors.muted,
            ),
          ),
          if (timeSec != null)
            Text(
              '$timeSec ثانية',
              style: TextStyle(color: colors.muted, fontSize: 12),
            ),
        ],
      ),
    );
  }
}
