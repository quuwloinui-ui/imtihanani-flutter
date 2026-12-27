import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/theme_provider.dart';

class PerfPoint {
  final int studentPct;
  final int? avgPct;
  final String title;

  const PerfPoint({required this.studentPct, this.avgPct, required this.title});
}

class PerfChart extends StatelessWidget {
  final List<PerfPoint> points;

  const PerfChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          for (final point in points.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          point.title.trim().isEmpty
                              ? 'امتحان مصحّح'
                              : point.title,
                          style: TextStyle(
                            color: c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${point.studentPct}%',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: c.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (point.studentPct / 100).clamp(0.0, 1.0),
                    semanticsLabel: point.title,
                    semanticsValue: '${point.studentPct}%',
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: c.border,
                    color: c.primary,
                  ),
                  if (point.avgPct != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        'المتوسط: ${point.avgPct}%',
                        style: TextStyle(
                          color: c.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
