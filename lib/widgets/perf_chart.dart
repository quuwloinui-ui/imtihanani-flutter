import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/theme_provider.dart';

class PerfPoint {
  final int studentPct;
  final int? avgPct;
  final String title;

  const PerfPoint({
    required this.studentPct,
    this.avgPct,
    required this.title,
  });
}

class PerfChart extends StatelessWidget {
  final List<PerfPoint> points;

  const PerfChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 160,
        width: double.infinity,
        child: CustomPaint(
          painter: _PerfChartPainter(
            points: points,
            primary: c.primary,
            accent: c.warn,
            gridColor: c.border,
            labelColor: c.muted,
          ),
        ),
      ),
    );
  }
}

class _PerfChartPainter extends CustomPainter {
  final List<PerfPoint> points;
  final Color primary;
  final Color accent;
  final Color gridColor;
  final Color labelColor;

  _PerfChartPainter({
    required this.points,
    required this.primary,
    required this.accent,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const px = 30.0;
    const py = 18.0;
    final n = points.length;

    double xOf(int i) =>
        n == 1 ? size.width / 2 : px + (size.width - px - 12) * i / (n - 1);
    double yOf(int v) => size.height - py - (size.height - 2 * py) * v / 100.0;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (final t in [0, 50, 100]) {
      final y = yOf(t);
      canvas.drawLine(Offset(px, y), Offset(size.width - 8, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '$t',
          style: TextStyle(fontSize: 9, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(px - tp.width - 5, y - tp.height / 2));
    }

    // خط متوسط الطلاب (متقطع)
    final avgOffsets = <Offset>[];
    for (int i = 0; i < n; i++) {
      final a = points[i].avgPct;
      if (a != null) avgOffsets.add(Offset(xOf(i), yOf(a)));
    }
    if (avgOffsets.length > 1) {
      final avgPaint = Paint()
        ..color = accent
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      for (int i = 0; i < avgOffsets.length - 1; i++) {
        _drawDashedLine(canvas, avgOffsets[i], avgOffsets[i + 1], avgPaint);
      }
    }

    // خط الطالب
    final stuOffsets =
        List.generate(n, (i) => Offset(xOf(i), yOf(points[i].studentPct)));
    if (stuOffsets.length > 1) {
      final path = Path()..moveTo(stuOffsets.first.dx, stuOffsets.first.dy);
      for (int i = 1; i < stuOffsets.length; i++) {
        path.lineTo(stuOffsets[i].dx, stuOffsets[i].dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = primary
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }

    final avgDotPaint = Paint()..color = accent;
    final stuDotPaint = Paint()..color = primary;
    for (int i = 0; i < n; i++) {
      final p = points[i];
      if (p.avgPct != null) {
        canvas.drawCircle(Offset(xOf(i), yOf(p.avgPct!)), 3, avgDotPaint);
      }
      canvas.drawCircle(Offset(xOf(i), yOf(p.studentPct)), 4, stuDotPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(fontSize: 9, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
          canvas, Offset(xOf(i) - tp.width / 2, size.height - tp.height - 2));
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    final total = (p2 - p1).distance;
    const dash = 5.0;
    const gap = 4.0;
    final dir = (p2 - p1) / total;
    double d = 0;
    while (d < total) {
      final end = (d + dash).clamp(0.0, total);
      canvas.drawLine(p1 + dir * d, p1 + dir * end, paint);
      d += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _PerfChartPainter oldDelegate) => true;
}
