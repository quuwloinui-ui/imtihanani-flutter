import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../providers/dream_radar_provider.dart';
import '../../../widgets/status_tag.dart';

class DreamRadarSummaryCard extends StatelessWidget {
  final VoidCallback onOpen;

  const DreamRadarSummaryCard({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final radar = context.watch<DreamRadarProvider>();
    final predicted = radar.predictedAverage;
    final target = radar.targetAverage;
    final gap = radar.gapToTarget;
    final progress = target > 0 ? (predicted / target).clamp(0.0, 1.0) : 0.0;
    final qualified = radar.isQualified;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: c.gold.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.goldSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.gold.withValues(alpha: 0.4)),
                    ),
                    child: Icon(Icons.radar_rounded, color: c.gold, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'رادار حلمك',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(width: 6),
                            StatusTag(
                              qualified
                                  ? 'مؤهل للقبول ✓'
                                  : 'متبقي ${gap.toStringAsFixed(1)}%',
                              tone: qualified ? TagTone.green : TagTone.orange,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          radar.customTarget != null
                              ? 'الهدف المخصص: ${target.toStringAsFixed(1)}%'
                              : '${radar.selectedCollege.name} (${radar.selectedCollege.university})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_back_ios_new_rounded,
                      size: 16, color: c.muted),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'المعدل المتوقع: ${predicted.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.primary,
                    ),
                  ),
                  Text(
                    'القبول المركزي: ${target.toStringAsFixed(1)}%',
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: c.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    qualified ? c.ok : c.gold,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    radar.realGradedSubjectCount > 0
                        ? 'محسوب من ${radar.realGradedSubjectCount} مواد ممتحنة'
                        : 'اضغط لضبط هدفك ومحاكاة درجاتك',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  Text(
                    'افتح الرادار ←',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.gold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
