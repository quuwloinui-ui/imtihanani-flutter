import '../core/l10n/app_strings.dart';
import 'dart:typed_data';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import '../core/utils/formatters.dart';
import '../models/stats_model.dart';

class PdfExportService {
  static Future<Uint8List> buildResultsPdf(ExamStats stats) async {
    final fontRegular = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-400.ttf'));
    final fontBold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-700.ttf'));

    final pdf = pw.Document(
      title: '${stats.title} - نتائج',
      author: 'منصة امتحاناتي',
    );

    final primary = PdfColor.fromHex('#1e3a8a');
    final textCol = PdfColor.fromHex('#1b2236');
    final mutedCol = PdfColor.fromHex('#66708a');
    final lineCol = PdfColor.fromHex('#d6dcea');
    final zebraCol = PdfColor.fromHex('#f4f6fb');
    final headerTint = PdfColor.fromHex('#e3e9f8');
    final okCol = PdfColor.fromHex('#15803d');
    final warnCol = PdfColor.fromHex('#c2410c');
    final errCol = PdfColor.fromHex('#b91c1c');

    final rows = List<StatsRow>.from(stats.rows)
      ..sort((a, b) => a.name.compareTo(b.name));

    final today = intl.DateFormat('d MMMM yyyy', 'ar').format(DateTime.now());
    final gradedN = stats.graded;

    pw.Widget tile(String label, String val) => pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: pw.BoxDecoration(
              color: zebraCol,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: lineCol, width: 0.8),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  val,
                  style: pw.TextStyle(
                      font: fontBold, fontSize: 13, color: primary),
                  textAlign: pw.TextAlign.center,
                  textDirection: pw.TextDirection.rtl,
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  label,
                  style: pw.TextStyle(
                      font: fontRegular, fontSize: 8.5, color: mutedCol),
                  textAlign: pw.TextAlign.center,
                  textDirection: pw.TextDirection.rtl,
                ),
              ],
            ),
          ),
        );

    // حزمة pdf ترسم عناصر Row و Table من اليسار لليمين، لذا نعكس الترتيب ليظهر التقرير RTL من اليمين لليسار
    final summaryTilesRtl = <pw.Widget>[
      tile(
          'الأعلى / الأدنى',
          gradedN > 0
              ? '${Formatters.formatNum(stats.hi)} / ${Formatters.formatNum(stats.lo)}'
              : '—'),
      pw.SizedBox(width: 6),
      tile(
          AppStrings.average,
          gradedN > 0
              ? '${Formatters.formatNum(stats.avg)} / ${Formatters.formatNum(stats.max)}'
              : '—'),
      pw.SizedBox(width: 6),
      tile(AppStrings.gradedLabel, '$gradedN'),
      pw.SizedBox(width: 6),
      tile(AppStrings.notSubmittedPlural, '${stats.none}'),
      pw.SizedBox(width: 6),
      tile(AppStrings.submitted, '${stats.submitted}'),
      pw.SizedBox(width: 6),
      tile(AppStrings.students, '${stats.total}'),
    ];

    final headerCellsRtl = <pw.Widget>[
      _hCell('#', fontBold),
      _hCell(AppStrings.name, fontBold),
      _hCell(AppStrings.group, fontBold),
      _hCell('الحالة', fontBold),
      ...stats.examQs.map((q) =>
          _hCell('${q.n}\nمن ${Formatters.formatNum(q.max)}', fontBold)),
      _hCell('المجموع\nمن ${Formatters.formatNum(stats.max)}', fontBold),
    ].reversed.toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox.shrink()
            : pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text(
                    '${stats.title}  ·  نتائج الامتحان',
                    style: pw.TextStyle(fontSize: 9, color: mutedCol),
                    textAlign: pw.TextAlign.right,
                    textDirection: pw.TextDirection.rtl,
                  ),
                ),
              ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: lineCol, width: 0.8)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(today,
                  style: pw.TextStyle(fontSize: 8.5, color: mutedCol),
                  textDirection: pw.TextDirection.rtl),
              pw.Text('صفحة ${ctx.pageNumber} من ${ctx.pagesCount}',
                  style: pw.TextStyle(fontSize: 8.5, color: mutedCol),
                  textDirection: pw.TextDirection.rtl),
              pw.Text('نتائج الامتحان',
                  style: pw.TextStyle(fontSize: 8.5, color: mutedCol),
                  textDirection: pw.TextDirection.rtl),
            ],
          ),
        ),
        build: (ctx) => [
          // ترويسة التقرير بمحاذاة يمين صريحة
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: primary,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  stats.title,
                  style: pw.TextStyle(
                      font: fontBold, fontSize: 18, color: PdfColors.white),
                  textAlign: pw.TextAlign.right,
                  textDirection: pw.TextDirection.rtl,
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'تقرير نتائج الامتحان  ·  ${Formatters.formatDateTime(stats.start)}',
                  style:
                      const pw.TextStyle(fontSize: 10, color: PdfColors.white),
                  textAlign: pw.TextAlign.right,
                  textDirection: pw.TextDirection.rtl,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          // بطاقات الملخص من اليمين لليسار
          pw.Row(children: summaryTilesRtl),
          pw.SizedBox(height: 14),
          // جدول النتائج من اليمين لليسار (# والاسم يميناً والمجموع يساراً)
          pw.Table(
            border: pw.TableBorder(
              horizontalInside: pw.BorderSide(color: lineCol, width: 0.6),
              bottom: pw.BorderSide(color: primary, width: 1.5),
            ),
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: primary),
                children: headerCellsRtl,
              ),
              for (int i = 0; i < rows.length; i++)
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                      color: i.isOdd ? zebraCol : PdfColors.white),
                  children: <pw.Widget>[
                    _dCell('${i + 1}', fontRegular, mutedCol),
                    _dCell(rows[i].name, fontBold, textCol,
                        align: pw.TextAlign.right),
                    _dCell(rows[i].group.isEmpty ? '—' : rows[i].group,
                        fontRegular, mutedCol,
                        align: pw.TextAlign.right),
                    _dCell(
                      rows[i].graded
                          ? 'مُصحّح'
                          : (rows[i].n > 0
                              ? 'بانتظار التصحيح'
                              : AppStrings.notSubmitted),
                      fontBold,
                      rows[i].graded
                          ? okCol
                          : (rows[i].n > 0 ? warnCol : mutedCol),
                    ),
                    for (int qi = 0; qi < stats.examQs.length; qi++)
                      _dCell(
                        rows[i].graded
                            ? Formatters.formatNum(qi < rows[i].scores.length
                                ? (rows[i].scores[qi] ?? 0)
                                : 0)
                            : '—',
                        fontRegular,
                        rows[i].graded ? textCol : mutedCol,
                      ),
                    _dCell(
                      rows[i].graded
                          ? Formatters.formatNum(rows[i].total)
                          : '—',
                      fontBold,
                      !rows[i].graded
                          ? mutedCol
                          : ((stats.max > 0 &&
                                  rows[i].total / stats.max * 100 < 50)
                              ? errCol
                              : (stats.max > 0 &&
                                      rows[i].total / stats.max * 100 >= 80)
                                  ? okCol
                                  : textCol),
                    ),
                  ].reversed.toList(),
                ),
              if (gradedN > 0)
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: headerTint),
                  children: <pw.Widget>[
                    _dCell('', fontBold, primary),
                    _dCell('متوسط الدرجات', fontBold, primary,
                        align: pw.TextAlign.right),
                    _dCell('', fontBold, primary),
                    _dCell('', fontBold, primary),
                    for (int qi = 0; qi < stats.examQs.length; qi++)
                      _dCell(
                        qi < stats.qs.length
                            ? Formatters.formatNum(stats.qs[qi].avg)
                            : '—',
                        fontBold,
                        primary,
                      ),
                    _dCell(Formatters.formatNum(stats.avg), fontBold, primary),
                  ].reversed.toList(),
                ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _hCell(String text, pw.Font font) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: pw.Text(
          text,
          style:
              pw.TextStyle(font: font, fontSize: 8.5, color: PdfColors.white),
          textAlign: pw.TextAlign.center,
          textDirection: pw.TextDirection.rtl,
        ),
      );

  static pw.Widget _dCell(
    String text,
    pw.Font font,
    PdfColor color, {
    pw.TextAlign align = pw.TextAlign.center,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: pw.Text(
          text,
          style: pw.TextStyle(font: font, fontSize: 8.5, color: color),
          textAlign: align,
          textDirection: pw.TextDirection.rtl,
        ),
      );
}
