import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import 'vault_round.dart';

const mint = Color(0xff6ff5da);
const gold = Color(0xffffd582);
const ink = Color(0xff101a38);

class VaultPanel extends StatelessWidget {
  const VaultPanel({super.key, required this.child, this.radius = 24});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff125b70), Color(0xff112947), Color(0xff201c46)],
          stops: [0, .48, 1],
        ),
      ),
      child: CustomPaint(
        painter: const _Etching(),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: child,
        ),
      ),
    ),
  );
}

class _Etching extends CustomPainter {
  const _Etching();
  @override
  void paint(Canvas canvas, Size s) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .75
      ..color = const Color(0x186ff5da);
    for (var i = 0; i < 15; i++) {
      canvas.drawCircle(
        Offset(s.width * .02, -s.height * .22),
        s.height * .27 + i * 12,
        pen,
      );
    }
    pen
      ..style = PaintingStyle.fill
      ..color = const Color(0x287bdfff);
    for (double x = 10; x < s.width; x += 18) {
      for (double y = 10; y < s.height; y += 18) {
        if (x + y > s.width * .88) canvas.drawCircle(Offset(x, y), .8, pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Etching oldDelegate) => false;
}

/// The engraved outer wheel turns as each lock opens.
class VaultDial extends StatelessWidget {
  const VaultDial({
    super.key,
    required this.size,
    this.turn = 0,
    this.open = false,
  });
  final double size;
  final int turn;
  final bool open;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: turn * .48),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 540),
      curve: Curves.easeOutCubic,
      builder: (_, angle, _) => Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size.square(size), painter: _DialPainter(angle)),
          AnimatedScale(
            scale: open ? 1 : 0,
            curve: Curves.easeOutBack,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 350),
            child: Container(
              width: size * .48,
              height: size * .48,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: mint,
              ),
              child: Icon(
                Icons.lock_open_rounded,
                size: size * .29,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DialPainter extends CustomPainter {
  const _DialPainter(this.angle);
  final double angle;
  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.translate(s.width / 2, s.height / 2);
    canvas.scale(s.width / 100);
    final p = Paint();
    void disk(double r, List<Color> colors) {
      p
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
      canvas.drawCircle(Offset.zero, r, p);
      p.shader = null;
    }

    canvas.drawCircle(
      const Offset(0, 3),
      48,
      p..color = const Color(0x66041227),
    );
    disk(47, const [
      Color(0xffeaffff),
      Color(0xff4b9cae),
      Color(0xff1c4669),
      Color(0xffa8d8ff),
    ]);
    disk(44, const [Color(0xff0d1b35), Color(0xff193652)]);
    canvas.save();
    canvas.rotate(angle);
    for (var i = 0; i < 48; i++) {
      final major = i % 4 == 0;
      p
        ..color = major ? mint : const Color(0xff5193a6)
        ..strokeWidth = major ? 1.9 : .85
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(0, -41), Offset(0, major ? -35 : -38.5), p);
      canvas.rotate(math.pi / 24);
    }
    canvas.restore();
    disk(31, const [mint, Color(0xff236883), Color(0xff659ab5)]);
    disk(29, const [Color(0xff21466a), Color(0xff0b162d)]);
    canvas.drawCircle(
      Offset.zero,
      25,
      p
        ..color = const Color(0xff3e667e)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );
    final key = Path()
      ..moveTo(-4, -.5)
      ..lineTo(-6.5, 12)
      ..quadraticBezierTo(0, 15, 6.5, 12)
      ..lineTo(4, -.5)
      ..close();
    p
      ..style = PaintingStyle.fill
      ..color = gold;
    canvas.drawPath(key, p);
    canvas.drawCircle(const Offset(0, -5), 8, p);
    canvas.drawPath(
      Path()
        ..moveTo(-4, -48)
        ..lineTo(4, -48)
        ..lineTo(0, -41)
        ..close(),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DialPainter oldDelegate) => oldDelegate.angle != angle;
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.url)
    : qr = QrImage(
        QrCode.fromData(data: url, errorCorrectLevel: QrErrorCorrectLevel.M),
      );
  final String url;
  final QrImage qr;
  @override
  void paint(Canvas canvas, Size s) {
    final step = s.width / (qr.moduleCount + 8);
    final p = Paint()
      ..isAntiAlias = false
      ..color = Colors.white;
    canvas.drawRect(Offset.zero & s, p);
    p.color = ink;
    for (int r = 0; r < qr.moduleCount; r++) {
      for (int c = 0; c < qr.moduleCount; c++) {
        if (qr.isDark(r, c)) {
          canvas.drawRect(
            Rect.fromLTWH((c + 4) * step, (r + 4) * step, step, step),
            p,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => url != oldDelegate.url;
}

/// Fixed typography for the exported image, independent of the phone's settings.
/// Only the anonymous score, date and public challenge URL go into this frame.
class VaultPoster extends StatelessWidget {
  const VaultPoster({super.key, required this.round});
  final VaultRound round;
  @override
  Widget build(BuildContext context) {
    final date = round.day;
    final link = VaultInvite(date, round.total).link.toString();
    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        width: 360,
        height: 480,
        child: VaultPanel(
          radius: 0,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.school_outlined, color: mint, size: 23),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          'امتحاناتي',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          '${date.day} / ${date.month} / ${date.year}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            color: mint,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'خزنة السادس',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              '${round.total} / 9',
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                color: gold,
                                fontWeight: FontWeight.w900,
                                fontSize: 46,
                                height: 1.35,
                              ),
                            ),
                            const Text(
                              'مفاتيح هذه الجولة',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const VaultDial(size: 120),
                  ],
                ),
                const Spacer(),
                for (final (i, lock) in round.locks.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            lock.subject,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (int j = 0; j < 3; j++)
                          Container(
                            width: 42,
                            height: 28,
                            margin: const EdgeInsetsDirectional.only(start: 6),
                            decoration: BoxDecoration(
                              color: j < round.scores[i]
                                  ? mint
                                  : Colors.white12,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              j < round.scores[i]
                                  ? Icons.key_rounded
                                  : Icons.remove_rounded,
                              size: 20,
                              color: j < round.scores[i] ? ink : Colors.white54,
                            ),
                          ),
                      ],
                    ),
                  ),
                const Spacer(),
                const Divider(color: Colors.white24, height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تگدر تتحدّاني؟',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'امسح الرمز وجرّب نفس\nالألغاز بدون تسجيل',
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.65,
                                color: Color(0xffcde1fa),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Semantics(
                      label: 'رمز التحدّي',
                      child: CustomPaint(
                        size: const Size.square(102),
                        painter: _QrPainter(link),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
