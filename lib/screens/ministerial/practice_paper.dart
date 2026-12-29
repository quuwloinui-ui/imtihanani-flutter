import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';

import '../../core/data/ministerial_questions_2027.dart';
import 'paper_plan.dart';

// Fixed A4 coordinates keep line breaks and marks identical in both themes,
// the zoom view, and the PDF. Nothing from the answer key is drawn here.
const _width = 900.0;
const _height = 1273.0;
const _margin = 46.0;
const _end = _height - 81;
const _ink = Color(0xff0b0b0b);
const _arabic = TextStyle(
  inherit: false,
  fontFamily: 'PaperNaskh',
  fontFamilyFallback: ['PaperSymbols', 'Cairo'],
  color: _ink,
  fontWeight: FontWeight.w700,
  height: 1.28,
  leadingDistribution: TextLeadingDistribution.even,
);

class _Run {
  _Run(
    this.text,
    this.x,
    this.y,
    this.width,
    double size, {
    this.sectionStart = false,
    this.align = TextAlign.right,
    this.direction = TextDirection.rtl,
  }) : style = _arabic.copyWith(fontSize: size) {
    final tp = painter();
    height = tp.height;
    tp.dispose();
  }
  final bool sectionStart;
  final String text;
  final TextStyle style;
  final TextAlign align;
  final TextDirection direction;
  final double x, width;
  double y;
  late final double height;
  TextPainter painter() => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textAlign: align,
    textScaler: TextScaler.noScaling,
    locale: const Locale('ar'),
  )..layout(minWidth: width, maxWidth: width);
  Widget widget() => Positioned(
    top: y,
    left: x,
    width: width,
    child: Text(
      text,
      style: style,
      textScaler: TextScaler.noScaling,
      locale: const Locale('ar'),
      textDirection: direction,
      textAlign: align,
    ),
  );
}

// A small monochrome book and check identify the training platform.
class _PaperChrome extends CustomPainter {
  const _PaperChrome();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final pen = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    const center = Offset(450, 81);
    canvas.drawCircle(center, 34, pen);
    canvas.drawCircle(center, 30, pen..strokeWidth = 1);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    final book = Path()
      ..moveTo(-19, -10)
      ..quadraticBezierTo(-9, -12, 0, -6)
      ..quadraticBezierTo(9, -12, 19, -10)
      ..lineTo(19, 13)
      ..quadraticBezierTo(8, 11, 0, 17)
      ..quadraticBezierTo(-8, 11, -19, 13)
      ..close()
      ..moveTo(0, -6)
      ..lineTo(0, 17);
    canvas.drawPath(
      book,
      pen
        ..strokeWidth = 2.3
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-7, -17)
        ..lineTo(-2, -13)
        ..lineTo(7, -21),
      pen
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3,
    );
    canvas.restore();
    pen.strokeWidth = .9;
    canvas.drawLine(
      const Offset(_margin, 149),
      const Offset(_width - _margin, 149),
      pen,
    );
    canvas.drawLine(
      const Offset(_margin, _end + 14),
      const Offset(_width - _margin, _end + 14),
      pen,
    );
  }

  @override
  bool shouldRepaint(_PaperChrome oldDelegate) => false;
}

class PaperDocument {
  PaperDocument({
    required this.subject,
    required this.branch,
    required this.kind,
    required this.time,
    required this.count,
    required this.marks,
    required this.sections,
    int? year,
  }) : year = year ?? DateTime.now().year {
    _paginate();
  }
  final String subject, branch, kind, time;
  final int count, marks, year;
  final List<PaperSection> sections;
  final _pages = <List<_Run>>[];
  int get pageCount => _pages.length;
  int get total => count * marks;
  static final _startsEnglish = RegExp('^[^a-zA-Zء-ي]*[a-zA-Z]');

  List<_Run> _header() {
    final instruction = count == sections.length
        ? 'أجب عن جميع الأسئلة.'
        : 'أجب عن $count من الأسئلة الآتية فقط.';
    return [
      _Run(
        'اللجنة الدائمة للامتحانات العامة\nالدراسة : الإعدادية / $branch\nالمادة : $subject',
        513,
        43,
        341,
        19,
      ),
      _Run(
        'جمهورية العراق - وزارة التربية\n$kind  ( \u2066${year - 1} / $year\u2069 )\nالوقت : $time',
        46,
        43,
        305,
        19,
        align: TextAlign.center,
      ),
      _Run(
        'اسم الطالب : ..............................................',
        522,
        119,
        332,
        17.5,
      ),
      _Run(
        'الرقم الامتحاني : ...................................',
        46,
        119,
        305,
        17.5,
        align: TextAlign.center,
      ),
      _Run('امتحاناتي', 370, 119, 160, 16, align: TextAlign.center),
      _Run(
        'ملاحظة : $instruction  لكل سؤال ( $marks ) درجة.',
        188,
        158,
        666,
        19.5,
      ),
      _Run('المجموع : $total درجة', 46, 158, 142, 17, align: TextAlign.left),
    ];
  }

  List<List<_Run>> _rows(double size) {
    final rows = <List<_Run>>[];
    for (final (i, section) in sections.indexed) {
      for (final (j, part) in section.indexed) {
        final label = part.points >= 3 && part.points <= 10 ? 'درجات' : 'درجة';
        final rowsOfPart = <_Run>[
          if (j == 0) _Run('س${i + 1} /', 793, 0, 61, size, sectionStart: true),
          if (part.letter.isNotEmpty)
            _Run(
              '${part.letter})',
              754,
              0,
              34,
              size,
              direction: TextDirection.ltr,
            ),
        ];
        final grade = _Run(
          '( ${part.points} $label )',
          39,
          0,
          106,
          16.8,
          align: TextAlign.center,
        );
        var offset = 0.0;
        for (final (k, item) in part.prompts.indexed) {
          final numbered = part.prompts.length > 1;
          final txt = scientificText(item.printedPrompt);
          final english =
              _startsEnglish.hasMatch(txt) && !RegExp('[ء-ي]').hasMatch(txt);
          if (numbered) {
            rowsOfPart.add(
              _Run(
                '${k + 1})',
                716,
                offset,
                30,
                size - 1,
                direction: TextDirection.ltr,
              ),
            );
          }
          final run = _Run(
            txt,
            153,
            offset,
            numbered ? 556 : 589,
            size,
            direction: english ? TextDirection.ltr : TextDirection.rtl,
            align: english ? TextAlign.left : TextAlign.right,
          );
          rowsOfPart.add(run);
          offset += run.height + 1;
        }
        grade.y = math.max(0, (offset - grade.height) / 2);
        rows.add([...rowsOfPart, grade]);
      }
    }
    return rows;
  }

  static double _rowHeight(List<_Run> row) =>
      row.fold<double>(0, (h, r) => math.max(h, r.y + r.height));
  static bool _first(List<_Run> row) => row.first.sectionStart;
  void _paginate() {
    const top = 195.0;
    const room = _end - top;
    late List<List<_Run>> rows;
    late double used;
    for (final size in [21.0, 19.5, 18.0, 16.5]) {
      rows = _rows(size);
      used = rows.fold(
        0.0,
        (sum, row) => sum + _rowHeight(row) + (_first(row) ? 9 : 3),
      );
      if (used <= room) break;
    }
    if (used > room) rows = _rows(19);
    final padding = rows.isEmpty
        ? 0.0
        : ((room - used) / rows.length).clamp(0.0, 19.0);
    final heights = [
      for (final row in rows) _rowHeight(row) + (_first(row) ? 9 : 3) + padding,
    ];
    var cursor = top;
    var page = _header();
    _pages.add(page);
    int question = 0;
    for (final (i, row) in rows.indexed) {
      var required = heights[i];
      if (_first(row)) {
        question++;
        var group = required;
        for (int k = i + 1; k < rows.length && !_first(rows[k]); k++) {
          group += heights[k];
        }
        if (group <= room) required = group;
      }
      if (cursor > top && cursor + required > _end + .1) {
        page = _header();
        _pages.add(page);
        cursor = top;
        if (!_first(row)) {
          row.add(_Run('س$question /', 793, 0, 61, 18));
        }
      }
      for (final run in row) {
        run.y += cursor + (_first(row) ? 7 : 1);
      }
      page.addAll(row);
      cursor += heights[i];
    }
    for (final (index, runs) in _pages.indexed) {
      runs.addAll([
        _Run('نموذج تدريبي غير رسمي', 554, _end + 22, 300, 16),
        _Run(
          index == _pages.length - 1 ? 'انتهت الأسئلة' : 'يتبع',
          330,
          _end + 22,
          240,
          17,
          align: TextAlign.center,
        ),
        _Run(
          'صفحة ${index + 1} من $pageCount',
          46,
          _end + 22,
          240,
          16,
          align: TextAlign.left,
        ),
      ]);
    }
  }

  Widget page(int index) => SizedBox(
    width: _width,
    height: _height,
    child: CustomPaint(
      painter: const _PaperChrome(),
      child: Stack(children: [for (final run in _pages[index]) run.widget()]),
    ),
  );

  Future<Uint8List> toPdf() async {
    final doc = PdfDocument();
    PdfInfo(doc, author: 'امتحاناتي', title: 'امتحان $subject');
    for (final runs in _pages) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(2);
      const _PaperChrome().paint(canvas, const Size(_width, _height));
      for (final run in runs) {
        final painter = run.painter();
        painter.paint(canvas, Offset(run.x, run.y));
        painter.dispose();
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(1800, 2546);
      picture.dispose();
      try {
        // The canvas is opaque. Pack RGB in place to avoid first encoding
        // and decoding full-size PNGs and compressing a redundant alpha mask.
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final pixels = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        var out = 0;
        for (int i = 0; i < pixels.length; i += 4) {
          pixels[out++] = pixels[i];
          pixels[out++] = pixels[i + 1];
          pixels[out++] = pixels[i + 2];
        }
        final sheet = PdfImage(
          doc,
          image: Uint8List.sublistView(pixels, 0, out),
          width: image.width,
          height: image.height,
          alpha: false,
        );
        const a4 = PdfPageFormat.a4;
        PdfPage(
          doc,
          pageFormat: a4,
        ).getGraphics().drawImage(sheet, 0, 0, a4.width, a4.height);
      } finally {
        image.dispose();
      }
    }
    return doc.save();
  }
}

class PracticePaper extends StatelessWidget {
  factory PracticePaper({
    Key? key,
    required String subject,
    required String branch,
    required String kind,
    required String time,
    required int count,
    required int marks,
    required List<MinisterialQaItem> items,
  }) => PracticePaper.preview(
    PaperDocument(
      subject: subject,
      branch: branch,
      kind: kind,
      time: time,
      count: count,
      marks: marks,
      sections: [
        for (final q in items)
          [
            PaperPart('', marks, [q]),
          ],
      ],
    ),
    key: key,
  );

  const PracticePaper.preview(this.document, {super.key});
  final PaperDocument document;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < document.pageCount; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          FittedBox(fit: BoxFit.fitWidth, child: document.page(i)),
        ],
      ],
    ),
  );
}
