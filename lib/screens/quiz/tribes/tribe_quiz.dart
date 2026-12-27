import 'package:material_ui/material_ui.dart';
import '../../../repositories/quiz_repository.dart';

class TribeQuiz extends StatefulWidget {
  const TribeQuiz(this.sheet, {super.key});
  final Map sheet;
  @override
  State<TribeQuiz> createState() => _TribeQuizState();
}

class _TribeQuizState extends State<TribeQuiz> {
  late final List qs = widget.sheet['questions'];
  late final answers = List<int>.filled(qs.length, -1);
  int index = 0;
  bool busy = false;
  Future<void> submit() async {
    if (busy || answers.contains(-1)) return;
    setState(() => busy = true);
    try {
      final res = await QuizRepository.instance.api.post(
          'tribe/submit', {'week': widget.sheet['week'], 'answers': answers});
      if (mounted) Navigator.pop(context, res);
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = qs[index];
    final opts = q['opts'] as List;
    return Scaffold(
        appBar: AppBar(title: const Text('بطولة القبيلتين')),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
          LinearProgressIndicator(value: (index + 1) / qs.length),
          const SizedBox(height: 16),
          Text('السؤال ${index + 1} من ${qs.length} • محاولة واحدة لكل أسبوع'),
          const SizedBox(height: 20),
          Text(q['t'], style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          for (var j = 0; j < opts.length; j++)
            Card(
                child: ListTile(
                    selected: answers[index] == j,
                    leading: Icon(answers[index] == j
                        ? Icons.check_circle
                        : Icons.circle_outlined),
                    title: Text(opts[j]),
                    onTap: busy
                        ? null
                        : () => setState(() => answers[index] = j))),
          const SizedBox(height: 20),
          Row(children: [
            if (index > 0)
              TextButton(
                  onPressed: busy ? null : () => setState(() => index--),
                  child: const Text('السابق')),
            const Spacer(),
            FilledButton(
                onPressed: busy || answers[index] < 0
                    ? null
                    : index == qs.length - 1
                        ? submit
                        : () => setState(() => index++),
                child: Text(busy
                    ? 'جارٍ التسليم…'
                    : index == qs.length - 1
                        ? 'تسليم الإجابات'
                        : 'التالي'))
          ])
        ])));
  }
}
