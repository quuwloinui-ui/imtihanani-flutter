import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/exam_model.dart';
import '../../../widgets/status_tag.dart';

/// بطاقة معلومات الامتحان مع العدّاد التنازلي (قبل البدء / أثناء الامتحان).
class ExamInfoCard extends StatelessWidget {
  final ExamModel exam;
  final ExamStatus status;
  final int nowMs;
  const ExamInfoCard(
      {super.key,
      required this.exam,
      required this.status,
      required this.nowMs});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final e = exam;
    final st = status;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(e.title,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: c.text)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${Formatters.formatDateTime(e.start)} · ${e.mins} دقيقة',
                    style: TextStyle(color: c.muted, fontSize: 13)),
                examStatusTag(st),
              ],
            ),
            if (st == ExamStatus.up) ...[
              const SizedBox(height: 12),
              Center(
                child: Text(
                  Formatters.formatClock(e.start - nowMs),
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: c.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Center(child: Text('يبدأ بعد', style: TextStyle(color: c.muted))),
            ],
            if (st == ExamStatus.open) ...[
              const SizedBox(height: 12),
              Builder(builder: (_) {
                final tot = e.mins * 60000;
                final lf = e.start + tot - nowMs;
                final urgent = lf < 300000;
                final progress = tot > 0 ? (1 - lf / tot).clamp(0.0, 1.0) : 1.0;
                return Column(
                  children: [
                    Text(
                      Formatters.formatClock(lf),
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: urgent ? c.no : c.warn,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: c.bg,
                        color: urgent ? c.no : c.warn,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('الوقت المتبقي', style: TextStyle(color: c.muted)),
                  ],
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
