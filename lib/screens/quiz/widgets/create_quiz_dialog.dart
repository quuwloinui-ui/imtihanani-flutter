import 'dart:io' show File;
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';

Future<bool?> showCreateQuizDialog(BuildContext context) async {
  final titleCtrl = TextEditingController();
  final minsCtrl = TextEditingController(text: '15');
  final questions = <QuizQuestionModel>[];

  final qTextCtrl = TextEditingController();
  final optCtrls = List.generate(4, (_) => TextEditingController());
  final ptsCtrl = TextEditingController(text: '10');
  int correctIdx = 0;
  String bookletSubject = AppConstants.iraqi6thSubjects.first;

  final created = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: const Text('إنشاء امتحان أونلاين (نقاط)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                      labelText: 'عنوان المسابقة / الامتحان')),
              const SizedBox(height: 8),
              TextField(
                controller: minsCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'المدة (بالدقائق)'),
              ),
              const Divider(height: 20),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(ctx)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                        '🤖 توليد الأسئلة والأجوبة من الملزمة (سادس إعدادي)',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 4),
                    const Text(
                        'اختر المادة ثم ارفع ملف الملزمة (PDF/TXT) لتوليد الأسئلة وحفظها دائماً لكل الطلاب:',
                        style: TextStyle(fontSize: 11.5)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: bookletSubject,
                      items: AppConstants.iraqi6thSubjects
                          .map((sub) =>
                              DropdownMenuItem(value: sub, child: Text(sub)))
                          .toList(),
                      onChanged: (v) => setS(() => bookletSubject =
                          v ?? AppConstants.iraqi6thSubjects.first),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final picked = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['pdf', 'txt'],
                          withData: false,
                        );
                        if (picked == null || picked.files.isEmpty) return;
                        if (!ctx.mounted) return;
                        final file = picked.files.first;
                        if (file.size > 12 * 1024 * 1024) {
                          showAppToast(
                              ctx, 'الحد الأقصى لحجم الملزمة 12 ميجابايت',
                              isError: true);
                          return;
                        }
                        final Uint8List? bytes = file.bytes ??
                            (file.path != null
                                ? await File(file.path!).readAsBytes()
                                : null);
                        if (bytes == null) {
                          showAppToast(ctx, 'تعذّر قراءة الملف', isError: true);
                          return;
                        }
                        if (bytes.length > 12 * 1024 * 1024) {
                          showAppToast(
                              ctx, 'الحد الأقصى لحجم الملزمة 12 ميجابايت',
                              isError: true);
                          return;
                        }
                        showAppToast(
                            ctx, 'جارٍ قراءة الملزمة وتوليد الأسئلة والحلول…');
                        try {
                          final isPdf =
                              (file.extension ?? '').toLowerCase() == 'pdf';
                          final res = await ApiClient.instance
                              .post('quiz/generate-from-booklet', {
                            'saveToBank': true,
                            'subject': bookletSubject,
                            'count': 10,
                            if (isPdf)
                              'pdfBase64': base64Encode(bytes)
                            else
                              'text': utf8.decode(bytes, allowMalformed: true),
                          });
                          if (!ctx.mounted) return;
                          final gen = ((res['questions'] as List?) ?? [])
                              .whereType<Map>()
                              .map((e) => QuizQuestionModel.fromJson(
                                  Map<String, dynamic>.from(e)))
                              .toList();
                          if (gen.isEmpty) {
                            showAppToast(
                                ctx, 'لم يتم استخراج أسئلة، جرّب ملفاً أوضح',
                                isError: true);
                            return;
                          }
                          setS(() => questions.addAll(gen));
                          showAppToast(ctx,
                              'تم توليد ${gen.length} سؤال مع حلولها من الملزمة ✓');
                        } catch (e) {
                          if (!ctx.mounted) return;
                          showAppToast(ctx, e.toString(), isError: true);
                        }
                      },
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: const Text(
                          '📄 رفع ملزمة وتوليد الأسئلة وحفظها بالبنك'),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final res = await ApiClient.instance.get('bank');
                          if (!ctx.mounted) return;
                          final bank = ((res['questions'] as List?) ?? [])
                              .whereType<Map>()
                              .map((e) => BankQuestionModel.fromJson(
                                  Map<String, dynamic>.from(e)))
                              .toList();
                          if (bank.isEmpty) {
                            showAppToast(ctx, 'بنك الأسئلة فارغ حالياً',
                                isError: true);
                            return;
                          }
                          setS(() => questions.addAll(
                              bank.take(10).map((b) => b.toQuizQuestion())));
                          showAppToast(ctx,
                              'تم سحب ${bank.take(10).length} سؤال من بنك الأسئلة ✓');
                        } catch (e) {
                          showAppToast(ctx, e.toString(), isError: true);
                        }
                      },
                      icon: const Icon(Icons.library_books_outlined, size: 18),
                      label: const Text('📥 سحب أسئلة من بنك الأسئلة الموجود'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 20),
              Text('الأسئلة المضافة (${questions.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                  controller: qTextCtrl,
                  decoration: const InputDecoration(labelText: 'نص السؤال')),
              const SizedBox(height: 6),
              for (int i = 0; i < 4; i++) ...[
                Row(
                  children: [
                    Radio<int>(
                      value: i,
                      groupValue: correctIdx,
                      onChanged: (v) => setS(() => correctIdx = v ?? 0),
                    ),
                    Expanded(
                      child: TextField(
                        controller: optCtrls[i],
                        decoration:
                            InputDecoration(labelText: 'الخيار ${i + 1}'),
                      ),
                    ),
                  ],
                ),
              ],
              TextField(
                controller: ptsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'نقاط السؤال'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  final qt = qTextCtrl.text.trim();
                  final opts = optCtrls.map((c) => c.text.trim()).toList();
                  if (qt.isEmpty || opts.any((o) => o.isEmpty)) {
                    showAppToast(ctx, 'أكمل نص السؤال والخيارات الأربعة',
                        isError: true);
                    return;
                  }
                  setS(() {
                    questions.add(QuizQuestionModel(
                      text: qt,
                      options: opts,
                      correctIndex: correctIdx,
                      points: int.tryParse(ptsCtrl.text.trim()) ?? 10,
                    ));
                    qTextCtrl.clear();
                    for (final c in optCtrls) {
                      c.clear();
                    }
                    correctIdx = 0;
                  });
                },
                child: const Text('+ إضافة السؤال للقائمة'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty || questions.isEmpty) {
                showAppToast(ctx, 'أدخل العنوان وأضف سؤالاً واحداً على الأقل',
                    isError: true);
                return;
              }
              try {
                await ApiClient.instance.post('quiz', {
                  'title': titleCtrl.text.trim(),
                  'start': DateTime.now().millisecondsSinceEpoch,
                  'mins': int.tryParse(minsCtrl.text.trim()) ?? 15,
                  'qs': questions.map((q) => q.toJson()).toList(),
                });
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) showAppToast(ctx, e.toString(), isError: true);
              }
            },
            child: const Text('نشر المسابقة'),
          ),
        ],
      ),
    ),
  );
  return created;
}
