import 'package:material_ui/material_ui.dart';
import '../core/data/ministerial_questions_2027.dart';

/// Only screens that consume the bank wait for its shared lazy load.
class QuestionBankGate extends StatefulWidget {
  const QuestionBankGate(this.child, {super.key});
  final Widget child;

  @override
  State<QuestionBankGate> createState() => _QuestionBankGateState();
}

class _QuestionBankGateState extends State<QuestionBankGate> {
  late Future<List<MinisterialQaItem>> _load =
      ensureMinisterialQuestionsLoaded();

  @override
  Widget build(BuildContext context) {
    if (isMinisterialQuestionsLoaded) return widget.child;
    return FutureBuilder<List<MinisterialQaItem>>(
      future: _load,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data?.isNotEmpty == true) return widget.child;
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('تعذّر تحميل بنك الأسئلة'),
            TextButton(
              onPressed: () => setState(() {
                _load = ensureMinisterialQuestionsLoaded();
              }),
              child: const Text('إعادة المحاولة'),
            ),
          ]),
        );
      },
    );
  }
}
