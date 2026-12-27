import 'package:material_ui/material_ui.dart';

const _cyan = Color(0xff00a8c6);
const _blue = Color(0xff0a84ff);
const _indigo = Color(0xff7d7aff);
const _ink = Color(0xff0b132b);

class BrandSplashScreen extends StatefulWidget {
  const BrandSplashScreen({super.key, required this.onCompleted});
  final VoidCallback onCompleted;

  @override
  State<BrandSplashScreen> createState() => _BrandSplashScreenState();
}

class _BrandSplashScreenState extends State<BrandSplashScreen>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2450),
  );
  bool _reported = false;

  void _finish() {
    if (!mounted || _reported) return;
    _reported = true;
    widget.onCompleted();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reported) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
      // The parent may still be building this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    } else if (!_clock.isAnimating && !_clock.isCompleted) {
      _clock.forward().then((_) => _finish());
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            radius: 1.15,
            center: const Alignment(0, -.12),
            colors: dark
                ? const [Color(0xff103655), _ink, Color(0xff14172c)]
                : const [
                    Color(0xffd2eaff),
                    Color(0xfff9fbff),
                    Color(0xffdfe2ff),
                  ],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, _) {
              final t = _clock.value;
              final reveal = _phase(t, .50, .78);
              final detail = _phase(t, .66, .90);
              return Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 20, 12, 60),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CustomPaint(
                              size: const Size(368, 194),
                              painter: _Emblem(t, dark),
                            ),
                            ClipRect(
                              clipper: _Reveal(reveal),
                              child: ShaderMask(
                                blendMode: BlendMode.srcIn,
                                shaderCallback: (bounds) {
                                  final x =
                                      bounds.width * (1 - reveal) - 40 * reveal;
                                  return LinearGradient(
                                    colors: [
                                      _cyan,
                                      _blue,
                                      Colors.white,
                                      dark ? Colors.white : _ink,
                                    ],
                                  ).createShader(
                                    Rect.fromLTWH(x, 0, 40, bounds.height),
                                  );
                                },
                                child: const Text(
                                  'منصة امتحاناتي',
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Opacity(
                              opacity: detail,
                              child: Column(
                                children: [
                                  Container(
                                    width: 188 * detail,
                                    height: 1,
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0x0000a8c6),
                                          _cyan,
                                          _blue,
                                          _indigo,
                                          Color(0x007d7aff),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'امتحانات السادس الإعدادي',
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: dark
                                          ? const Color(0xffc3d9f8)
                                          : const Color(0xff38486a),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 32),
                      child: Container(
                        width: 168,
                        height: 2,
                        color: (dark ? Colors.white : _ink).withValues(
                          alpha: .12,
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerRight,
                          widthFactor: t,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerRight,
                                end: Alignment.centerLeft,
                                colors: [Color(0xff007aff), _cyan],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

double _phase(double t, double start, double end) =>
    Interval(start, end, curve: Curves.easeInOut).transform(t);

class _Reveal extends CustomClipper<Rect> {
  const _Reveal(this.fraction);
  final double fraction;
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(size.width * (1 - fraction), 0, size.width, size.height);
  @override
  bool shouldReclip(_Reveal oldClipper) => fraction != oldClipper.fraction;
}

class _Emblem extends CustomPainter {
  const _Emblem(this.t, this.dark);
  final double t;
  final bool dark;

  static final _flight =
      (Path()
            ..moveTo(382, 116)
            ..cubicTo(300, 62, 250, 160, 183, 112)
            ..cubicTo(100, 53, 231, 19, 216, 91)
            ..cubicTo(202, 158, 83, 67, -12, 126))
          .computeMetrics()
          .first;

  static const _spectrum = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [_cyan, _blue, _indigo],
  );

  // The origin is the nib, shared by the travelling pen and the final mark.
  void _quill(Canvas c) {
    final plume = Path()
      ..moveTo(4, -8)
      ..cubicTo(6, -46, 38, -85, 90, -92)
      ..quadraticBezierTo(86, -66, 73, -49)
      ..lineTo(53, -42)
      ..lineTo(69, -43)
      ..quadraticBezierTo(62, -31, 49, -24)
      ..lineTo(32, -19)
      ..lineTo(42, -19)
      ..quadraticBezierTo(29, -11, 12, -9)
      ..quadraticBezierTo(36, -45, 72, -75)
      ..quadraticBezierTo(38, -53, 4, -8)
      ..close();
    c.drawPath(
      plume,
      Paint()
        ..shader = _spectrum.createShader(const Rect.fromLTWH(0, -92, 90, 92)),
    );
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(17, -31, 51, -57),
      Paint()
        ..color = dark ? const Color(0xfffbf2e1) : const Color(0xffc58f36)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t < .56) {
      final d = _flight.length * _phase(t, 0, .42);
      final tip = _flight.getTangentForOffset(d)!;
      final trail = _flight.extractPath(0, d);
      canvas.saveLayer(
        const Rect.fromLTWH(-60, -30, 490, 246),
        Paint()
          ..color = Colors.white.withValues(alpha: 1 - _phase(t, .34, .56)),
      );
      final brush = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..shader = _spectrum.createShader(Offset.zero & size);
      canvas.drawPath(
        trail,
        brush
          ..strokeWidth = 6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawPath(
        trail,
        brush
          ..maskFilter = null
          ..strokeWidth = 2,
      );
      canvas.translate(tip.position.dx, tip.position.dy);
      canvas.rotate(-tip.vector.dy * .28);
      canvas.scale(.66);
      canvas.drawCircle(
        Offset.zero,
        5,
        Paint()
          ..color = _cyan
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      _quill(canvas);
      canvas.restore();
    }
    final a = _phase(t, .32, .60);
    if (a == 0) return;
    canvas.save();
    canvas.translate(184, 100);
    if (a < 1) {
      canvas.saveLayer(
        const Rect.fromLTWH(-155, -155, 310, 310),
        Paint()..color = Colors.white.withValues(alpha: a),
      );
    }
    canvas.scale(.84 + .16 * a);
    canvas.drawCircle(
      Offset.zero,
      140,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x330a84ff), Color(0x145856d6), Color(0x005856d6)],
        ).createShader(const Rect.fromLTWH(-140, -140, 280, 280)),
    );
    final book = Path()
      ..moveTo(0, 43)
      ..quadraticBezierTo(-24, 23, -64, 24)
      ..lineTo(-64, 51)
      ..quadraticBezierTo(-25, 51, 0, 68)
      ..quadraticBezierTo(25, 51, 64, 51)
      ..lineTo(64, 24)
      ..quadraticBezierTo(24, 23, 0, 43)
      ..lineTo(0, 68);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..shader = _spectrum.createShader(const Rect.fromLTWH(-64, -10, 128, 80));
    canvas.drawPath(book, pen);
    canvas.drawPath(
      Path()
        ..moveTo(-43, -3)
        ..lineTo(-26, 14)
        ..lineTo(2, -17),
      pen..strokeWidth = 8,
    );
    canvas.translate(1, 14);
    _quill(canvas);
    if (a < 1) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Emblem oldDelegate) =>
      dark != oldDelegate.dark ||
      (oldDelegate.t < .60 && oldDelegate.t != t) ||
      t < .60;
}
