import 'package:material_ui/material_ui.dart';

/// Vector portraits and crests drawn locally. Only the catalog index travels.
class TribeArt extends StatelessWidget {
  const TribeArt(this.index, {super.key, this.member = false, this.size = 46});
  final int index;
  final bool member;
  final double size;
  static const inks = [
    0xff176450,
    0xff924523,
    0xff313b8f,
    0xff833763,
    0xff116378,
    0xff85373c,
    0xff514189,
    0xff305073
  ];
  static const marks = [
    Icons.bolt_rounded,
    Icons.local_fire_department,
    Icons.castle,
    Icons.diamond,
    Icons.waves,
    Icons.auto_awesome,
    Icons.rocket_launch,
    Icons.school
  ];
  static const names = [
    'البرق',
    'الشعلة',
    'القلعة',
    'الألماس',
    'الأمواج',
    'النجوم',
    'الصاروخ',
    'العلم'
  ];
  @override
  Widget build(BuildContext context) {
    final i = index % 8;
    return Semantics(
        label: member ? 'صورة العضو ${i + 1}' : 'شعار ${names[i]}',
        image: true,
        child: SizedBox.square(
            dimension: size,
            child: CustomPaint(
                painter: _Art(i, member),
                child: member
                    ? null
                    : Center(
                        child: Padding(
                            padding: EdgeInsets.only(bottom: size * .10),
                            child: Icon(marks[i],
                                size: size * .48, color: Colors.white))))));
  }
}

class _Art extends CustomPainter {
  const _Art(this.i, this.member);
  final int i;
  final bool member;
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 100);
    final ink = Color(TribeArt.inks[i]);
    final paint = Paint()
      ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(ink, Colors.white, .3)!, ink])
          .createShader(const Rect.fromLTWH(0, 0, 100, 100));
    if (!member) {
      final crest = Path()
        ..moveTo(50, 2)
        ..lineTo(95, 16)
        ..lineTo(92, 53)
        ..quadraticBezierTo(88, 79, 50, 99)
        ..quadraticBezierTo(12, 79, 8, 53)
        ..lineTo(5, 16)
        ..close();
      c.drawPath(crest, paint);
      c.translate(6, 6);
      c.scale(.88);
      c.drawPath(
          crest,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xffffd991));
      return;
    }
    c.clipPath(Path()..addOval(const Rect.fromLTWH(0, 0, 100, 100)));
    c.drawPaint(paint);
    final dark = Paint()..color = const Color(0xff252037);
    final skin = Paint()
      ..color = Color([0xfff7c197, 0xffce8864, 0xfff3ae81, 0xff9c6148][i % 4]);
    c.drawCircle(const Offset(50, 44), 34, dark);
    c.drawCircle(
        const Offset(50, 114), 40, Paint()..color = const Color(0xffffe9b7));
    c.drawCircle(const Offset(50, 47), 27, skin);
    if (i.isEven) {
      c.drawPath(
          Path()
            ..moveTo(20, 44)
            ..lineTo(25, 18)
            ..lineTo(70, 15)
            ..lineTo(80, 38)
            ..lineTo(59, 26)
            ..close(),
          dark);
    } else {
      c.drawOval(const Rect.fromLTWH(14, 14, 72, 19), dark);
      c.drawCircle(const Offset(50, 11), 12, dark);
    }
    for (final x in [39.0, 61.0]) {
      c.drawCircle(Offset(x, 47), 3, dark);
      if (i >= 4) {
        c.drawCircle(
            Offset(x, 47),
            9,
            Paint()
              ..color = dark.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2);
      }
    }
    c.drawPath(
        Path()
          ..moveTo(43, 60)
          ..quadraticBezierTo(50, 67, 57, 60),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = dark.color);
  }

  @override
  bool shouldRepaint(_Art old) => i != old.i || member != old.member;
}
