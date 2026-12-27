import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/data/subject_notes_2027.dart';
import '../core/storage/mistake_notebook_service.dart';

class StudyPdfService {
  static Future<Uint8List> _buildItemsPdf({
    required String title,
    required String subtitle,
    required List<({String badge, String heading, String body})> items,
  }) async {
    final fontRegular = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-400.ttf'));
    final fontBold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-700.ttf'));

    final pdf = pw.Document(title: title, author: 'منصة امتحاناتي');
    final primary = PdfColor.fromHex('#1e3a8a');
    final textCol = PdfColor.fromHex('#1b2236');
    final mutedCol = PdfColor.fromHex('#66708a');
    final lineCol = PdfColor.fromHex('#d6dcea');
    final cardBg = PdfColor.fromHex('#f8fafc');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(24),
        header: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(font: fontBold, fontSize: 16, color: primary),
              textDirection: pw.TextDirection.rtl,
            ),
            pw.Text(
              subtitle,
              style: pw.TextStyle(font: fontRegular, fontSize: 9.5, color: mutedCol),
              textDirection: pw.TextDirection.rtl,
            ),
            pw.SizedBox(height: 6),
            pw.Divider(color: lineCol, thickness: 1),
            pw.SizedBox(height: 6),
          ],
        ),
        build: (ctx) => items.map((it) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: lineCol, width: 0.8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  it.badge,
                  style: pw.TextStyle(font: fontBold, fontSize: 9, color: primary),
                  textDirection: pw.TextDirection.rtl,
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  it.heading,
                  style: pw.TextStyle(font: fontBold, fontSize: 11, color: textCol),
                  textDirection: pw.TextDirection.rtl,
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  it.body,
                  style: pw.TextStyle(
                      font: fontRegular, fontSize: 10, color: textCol, lineSpacing: 3),
                  textDirection: pw.TextDirection.rtl,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
    return pdf.save();
  }

  static Future<void> printSubjectNotes(
    String subject,
    List<SubjectNoteItem> notes,
  ) async {
    final items = notes
        .map((n) => (
              badge: '${n.category} · ${n.topic}',
              heading: n.title,
              body: n.content,
            ))
        .toList();
    await Printing.layoutPdf(
      name: 'ملاحظات_$subject.pdf',
      onLayout: (_) => _buildItemsPdf(
        title: 'ملاحظات وقواعد $subject (السادس الإعدادي)',
        subtitle: 'منصة امتحاناتي · مستخرجة حرفياً من الملازم (${items.length} ملاحظة)',
        items: items,
      ),
    );
  }

  static Future<void> printMistakeNotebook(
    String subjectLabel,
    List<MistakeItem> mistakes,
  ) async {
    final items = mistakes
        .map((m) => (
              badge: '${m.subject} · إتقان ${m.streak}/2',
              heading: m.question,
              body: 'الحل النموذجي:\n${m.modelAnswer}',
            ))
        .toList();
    await Printing.layoutPdf(
      name: 'دفتر_أخطائي_$subjectLabel.pdf',
      onLayout: (_) => _buildItemsPdf(
        title: 'دفتر الأخطاء للمراجعة — $subjectLabel',
        subtitle: 'منصة امتحاناتي · عدد الأخطاء: ${items.length}',
        items: items,
      ),
    );
  }
}
