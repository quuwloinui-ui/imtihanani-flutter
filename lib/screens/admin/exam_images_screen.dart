import '../../core/l10n/app_strings.dart';
import '../../repositories/exam_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/image_helper.dart';
import '../../models/exam_model.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_tag.dart';
import '../../core/utils/app_log.dart';

class ExamImagesScreen extends StatefulWidget {
  final ExamModel exam;
  const ExamImagesScreen({super.key, required this.exam});

  @override
  State<ExamImagesScreen> createState() => _ExamImagesScreenState();
}

class _ExamImagesScreenState extends State<ExamImagesScreen> {
  late ExamModel _exam;
  final ImagePicker _picker = ImagePicker();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _exam = widget.exam;
  }

  Future<void> _reloadExam() async {
    try {
      final res = await ExamRepository.instance.examsRaw();
      final list = ((res['exams'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final match = list.where((x) => x.id == _exam.id).toList();
      if (match.isNotEmpty && mounted) {
        setState(() => _exam = match.first);
      }
    } catch (e, st) {
      AppLog.error('exam_images_screen', e, st);
    }
  }

  Future<void> _uploadImages(String kind) async {
    final files = await _picker.pickMultiImage();
    if (files.isEmpty || !mounted) return;
    setState(() => _busy = true);
    int uploaded = 0;
    for (int i = 0; i < files.length; i++) {
      try {
        showAppToast(context, 'رفع ${i + 1} من ${files.length}…');
        final raw = await files[i].readAsBytes();
        final b64 = await compute(ImageHelper.compressExamImageBase64, raw);
        await ExamRepository.instance.uploadImage({
          'exam': _exam.id,
          'kind': kind,
          'd': b64,
        });
        uploaded++;
      } catch (e) {
        if (mounted) showAppToast(context, e.toString(), isError: true);
        break;
      }
    }
    if (uploaded > 0) {
      await _reloadExam();
      if (mounted) showAppToast(context, 'تم رفع $uploaded صورة');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _deleteImage(String picId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الصورة'),
        content: const Text('حذف الصورة؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(AppStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ExamRepository.instance.deleteImage(_exam.id, picId);
      await _reloadExam();
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: SubPageHeader(title: _exam.title),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text(
              'الأسئلة تظهر للطلاب عند بدء الامتحان، والإجابة النموذجية بعد انتهائه.',
              style: TextStyle(color: c.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            _sectionCard('q', 'صور الأسئلة', _exam.qimgs, c),
            _sectionCard('a', AppStrings.modelAnswer, _exam.aimgs, c),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(String kind, String title, List<String> ids, dynamic c) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: c.text)),
            const SizedBox(height: 8),
            ...ids.map((id) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AuthImage(
                        apiPath: 'pic?id=$id',
                        borderRadius: BorderRadius.circular(12),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton(
                        onPressed: () => _deleteImage(id),
                        style:
                            OutlinedButton.styleFrom(foregroundColor: c.error),
                        child: const Text('حذف الصورة'),
                      ),
                    ],
                  ),
                )),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _busy ? null : () => _uploadImages(kind),
              icon: const Icon(Icons.upload_rounded),
              label: const Text('+ رفع صور'),
            ),
          ],
        ),
      ),
    );
  }
}
