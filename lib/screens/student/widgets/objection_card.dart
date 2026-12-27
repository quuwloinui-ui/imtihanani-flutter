import '../../../core/l10n/app_strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../models/exam_model.dart';
import '../../../models/submission_model.dart';

/// حالة اعتراض الطالب على الدرجة (قيد النظر / رد المصحح / طلب جديد)
class ObjectionCard extends StatelessWidget {
  final ObjectionModel? objection;
  final ExamModel exam;
  final VoidCallback onRequest;
  const ObjectionCard(
      {super.key,
      required this.objection,
      required this.exam,
      required this.onRequest});

  @override
  Widget build(BuildContext context) {
    final e = exam;
    final ob = objection;
    final c = context.watch<ThemeProvider>().colors(context);
    String qLabel(int qIdx) => (qIdx >= 0 && qIdx < e.qs.length)
        ? e.qs[qIdx].n
        : AppStrings.overallGrade;

    if (ob != null && ob.status == 'open') {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('📩 طلب مراجعة قيد النظر',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('${qLabel(ob.q)}: ${ob.text}',
                  style: TextStyle(color: c.muted)),
            ],
          ),
        ),
      );
    }

    final again = ob == null || ob.n < 3;
    return Column(
      children: [
        if (ob != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('رد المصحح على طلبك',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(ob.reply),
                  const SizedBox(height: 4),
                  Text('${qLabel(ob.q)}: ${ob.text}',
                      style: TextStyle(color: c.muted, fontSize: 13)),
                ],
              ),
            ),
          ),
        if (again)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('هل لديك اعتراض على الدرجة؟',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('أرسل طلب مراجعة للمصحح مع ذكر السؤال والسبب.',
                      style: TextStyle(color: c.muted, fontSize: 13)),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: onRequest,
                    child: Text(
                        '🙋 ${ob != null ? "طلب مراجعة جديد" : "طلب مراجعة الدرجة"}'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
