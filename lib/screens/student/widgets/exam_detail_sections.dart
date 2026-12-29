import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/navigation/app_nav.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/exam_model.dart';
import '../../../models/stats_model.dart';
import '../../../models/submission_model.dart';
import '../../../providers/upload_queue_provider.dart';
import '../../../widgets/drawing_canvas.dart';
import '../../../widgets/fullscreen_viewer.dart';
import '../../../widgets/score_ring.dart';
import '../../../widgets/status_tag.dart';
import 'upload_queue_strip.dart';

class ExamUploadSection extends StatelessWidget {
  const ExamUploadSection({
    super.key,
    required this.colors,
    required this.queue,
    required this.onPickMulti,
    required this.onCapture,
    required this.onRetry,
  });

  final AppThemeColors colors;
  final List<UploadQueueItem> queue;
  final VoidCallback onPickMulti;
  final VoidCallback onCapture;
  final void Function(String id) onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'تسليم إجابتك',
              style: TextStyle(fontWeight: FontWeight.w700, color: colors.text),
            ),
            const SizedBox(height: 4),
            Text(
              'صوّر كل صفحة من إجابتك ثم اضغط «إضافة صور». تُضغط الصور وتُرفع تلقائياً، ويمكنك اختيار أكثر من صورة معاً، وحذف أي صورة بزر × أو استبدالها قبل إنهاء التسليم ضمن وقت الامتحان.',
              style: TextStyle(color: colors.muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onPickMulti,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('+ من المعرض'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCapture,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('📸 الكاميرا'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ),
              ],
            ),
            if (queue.isNotEmpty) ...[
              const SizedBox(height: 12),
              UploadQueueStrip(items: queue, onRetry: onRetry),
            ],
          ],
        ),
      ),
    );
  }
}

class ExamPagesSection extends StatelessWidget {
  const ExamPagesSection({
    super.key,
    required this.colors,
    required this.exam,
    required this.sub,
    required this.status,
    required this.userCode,
    required this.finishing,
    this.removing = false,
    this.onReorder,
    this.ordering = false,
    required this.onOpenGraded,
    required this.onReplacePage,
    this.onRemovePage,
    required this.onFinish,
  });

  final AppThemeColors colors;
  final ExamModel exam;
  final SubmissionModel sub;
  final ExamStatus status;
  final String userCode;
  final bool finishing;
  final bool removing;
  final bool ordering;
  final VoidCallback? onReorder;
  final void Function(int index) onOpenGraded;
  final void Function(int pageIndex) onReplacePage;
  final ValueChanged<SubmissionPage>? onRemovePage;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'الصفحات المستلمة: ${sub.n}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                    if (sub.done)
                      const StatusTag('تم إنهاء التسليم', tone: TagTone.green),
                    if (status == ExamStatus.open &&
                        !sub.done &&
                        !sub.graded &&
                        sub.n > 1 &&
                        sub.pages.every((p) => p.uploadKey.isNotEmpty) &&
                        onReorder != null)
                      TextButton.icon(
                        onPressed: finishing ? null : onReorder,
                        icon: const Icon(Icons.swap_vert),
                        label: const Text('ترتيب الصور'),
                      ),
                  ],
                ),
                if (sub.done && sub.doneAt > 0) ...[
                  const Divider(),
                  Text(
                    'إيصال تسليم • ${exam.title}',
                    style: TextStyle(
                      color: colors.ok,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text('وقت الاستلام ${Formatters.formatDateTime(sub.doneAt)}'),
                  if (sub.receipt.isNotEmpty)
                    SelectableText(
                      sub.receipt.toUpperCase(),
                      textDirection: TextDirection.ltr,
                    ),
                ],
              ],
            ),
          ),
        ),
        if (sub.graded && sub.n > 0) ...[
          const SizedBox(height: 8),
          Text(
            'أوراقك بعد التصحيح',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 6),
          for (int idx = 0; idx < sub.pages.length; idx++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: colors.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.border),
                          ),
                          child: Text(
                            'صفحة ${idx + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Spacer(),
                        StatusTag(
                          'الدرجة ${Formatters.formatNum(sub.total)}',
                          tone: TagTone.green,
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: () => onOpenGraded(idx),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          child: const Text(
                            '🔍 تكبير',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => onOpenGraded(idx),
                      child: AnnotatedPageWidget(
                        apiPath:
                            'img?e=${exam.id}&c=$userCode&i=${sub.pages[idx].i}',
                        strokes: idx < sub.annotations.length
                            ? sub.annotations[idx]
                            : const [],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ] else if (sub.n > 0) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: sub.pages.map((p) {
                      return Column(
                        children: [
                          Text(
                            'صفحة ${sub.pages.indexOf(p) + 1}',
                            style: TextStyle(color: colors.muted, fontSize: 12),
                          ),
                          Stack(
                            children: [
                              GestureDetector(
                                onTap: () => AppNav.push(
                                  context,
                                  FullscreenViewer(
                                    items: sub.pages
                                        .map(
                                          (x) => ViewerPageItem(
                                            apiPath:
                                                'img?e=${exam.id}&c=$userCode&i=${x.i}&v=${x.v}',
                                          ),
                                        )
                                        .toList(),
                                    initialIndex: sub.pages.indexOf(p),
                                  ),
                                  fullscreenDialog: true,
                                ),
                                child: AuthImage(
                                  apiPath:
                                      'img?e=${exam.id}&c=$userCode&i=${p.i}&v=${p.v}',
                                  width: 84,
                                  height: 112,
                                  fit: BoxFit.contain,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              if (status == ExamStatus.open &&
                                  !sub.done &&
                                  !sub.graded &&
                                  onRemovePage != null &&
                                  p.uploadKey.isNotEmpty)
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: IconButton.filled(
                                    tooltip: 'حذف الصورة رقم ${p.i + 1}',
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.black87,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: finishing
                                        ? null
                                        : () => onRemovePage!(p),
                                  ),
                                ),
                            ],
                          ),
                          if (status == ExamStatus.open &&
                              !sub.done &&
                              !sub.graded) ...[
                            const SizedBox(height: 4),
                            OutlinedButton(
                              onPressed: finishing
                                  ? null
                                  : () => onReplacePage(p.i),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(84, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              child: const Text(
                                'استبدال',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ],
                      );
                    }).toList(),
                  ),
                  if (status == ExamStatus.open &&
                      !sub.done &&
                      !sub.graded) ...[
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: finishing ? null : onFinish,
                      child: Text(
                        ordering
                            ? 'جارٍ حفظ الترتيب…'
                            : removing
                            ? 'جارٍ حذف الصورة…'
                            : finishing
                            ? 'جارٍ الإنهاء…'
                            : 'إنهاء التسليم',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ExamResultSection extends StatelessWidget {
  const ExamResultSection({
    super.key,
    required this.colors,
    required this.exam,
    required this.sub,
  });

  final AppThemeColors colors;
  final ExamModel exam;
  final SubmissionModel sub;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'النتيجة',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 10),
            ScoreRing(value: sub.total, max: exam.maxScore),
            const SizedBox(height: 12),
            for (int i = 0; i < exam.qs.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(exam.qs[i].n, style: TextStyle(color: colors.text)),
                    Text(
                      '${Formatters.formatNum(i < sub.scores.length ? (sub.scores[i] ?? 0) : 0)} / ${Formatters.formatNum(exam.qs[i].max)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ],
                ),
              ),
            if (sub.comment.isNotEmpty) ...[
              const Divider(),
              Text(
                'ملاحظة المصحح: ${sub.comment}',
                style: TextStyle(color: colors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ExamModelAnswerCard extends StatelessWidget {
  const ExamModelAnswerCard({
    super.key,
    required this.images,
    required this.onOpen,
  });

  final List<String> images;
  final void Function(int index) onOpen;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: const Text(
          AppStrings.modelAnswer,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          for (int i = 0; i < images.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: GestureDetector(
                onTap: () => onOpen(i),
                child: AuthImage(
                  apiPath: 'pic?id=${images[i]}',
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ExamRankingCard extends StatelessWidget {
  const ExamRankingCard({super.key, required this.colors, required this.rank});

  final AppThemeColors colors;
  final RankResult rank;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🏆 ترتيب الطلاب',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 8),
            if (rank.rows.isEmpty)
              Text(
                'لا توجد نتائج مصححة بعد',
                style: TextStyle(color: colors.muted),
              )
            else
              ...rank.rows.map(
                (r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      StatusTag(
                        '${r.rank}',
                        tone: r.rank <= 3 ? TagTone.orange : TagTone.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(r.name)),
                      if (r.me)
                        const Padding(
                          padding: EdgeInsetsDirectional.only(end: 6),
                          child: StatusTag('أنت', tone: TagTone.green),
                        ),
                      Text(
                        '${Formatters.formatNum(r.total)} / ${Formatters.formatNum(rank.max)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
