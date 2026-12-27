import 'package:material_ui/material_ui.dart';
import '../../core/data/ministerial_questions_2027.dart';

class PracticePaper extends StatelessWidget {
  const PracticePaper(
      {super.key,
      required this.subject,
      required this.branch,
      required this.kind,
      required this.time,
      required this.count,
      required this.marks,
      required this.items});
  final String subject, branch, kind, time;
  final int count, marks;
  final List<MinisterialQaItem> items;
  @override
  Widget build(BuildContext context) {
    const line = Divider(color: Colors.black, thickness: 1, height: 16);
    const bold = TextStyle(fontWeight: FontWeight.w700);
    return Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.black, width: 1.4)),
            child: DefaultTextStyle(
                style: const TextStyle(
                    color: Colors.black,
                    fontFamily: 'Cairo',
                    height: 1.65,
                    fontSize: 14,
                    fontWeight: FontWeight.w500),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                          'جمهورية العراق\nوزارة التربية\nاللجنة الدائمة للامتحانات العامة',
                          textAlign: TextAlign.center,
                          style: bold),
                      const Text('أسئلة الامتحان العام للدراسة الإعدادية',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 16)),
                      Text('نموذج تدريبي غير رسمي • $kind',
                          textAlign: TextAlign.center, style: bold),
                      line,
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                child: Text(
                                    'المادة / $subject\nالسادس الإعدادي / $branch',
                                    style: bold)),
                            Expanded(
                                child: Text(
                                    'الوقت / $time\nالدرجة الكلية / ${count * marks}',
                                    textAlign: TextAlign.end,
                                    style: bold))
                          ]),
                      line,
                      Text(
                          count == items.length
                              ? 'أجب عن جميع الأسئلة.'
                              : 'أجب عن $count من الأسئلة الآتية فقط.',
                          textAlign: TextAlign.center,
                          style: bold),
                      for (final (i, q) in items.indexed) ...[
                        line,
                        Row(children: [
                          Text('س${i + 1} /',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w900)),
                          const Spacer(),
                          Text('($marks درجة)', style: bold)
                        ]),
                        SelectableText(q.question,
                            textDirection:
                                RegExp(r'^[a-zA-Z]').hasMatch(q.question.trim())
                                    ? TextDirection.ltr
                                    : TextDirection.rtl),
                      ],
                      line,
                      const Text('انتهت الأسئلة',
                          textAlign: TextAlign.center, style: bold),
                    ]))));
  }
}
