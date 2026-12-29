import 'package:material_ui/material_ui.dart';

import '../../core/storage/mistake_notebook_service.dart';
import '../../core/constants/app_constants.dart';
import '../ministerial/ministerial_screen.dart';
import '../question_bank_gate.dart';

class DailyReview {
  static List<MistakeItem> focus(String? weakest) {
    final groups = <(String, String), List<MistakeItem>>{};
    for (final m in MistakeNotebookService.loadAll()) {
      if (m.modelAnswer.trim().isEmpty || m.question.trim().isEmpty) continue;
      groups.putIfAbsent((m.subject, m.chapter), () => []).add(m);
    }
    final options = groups.values.toList();
    if (options.isEmpty) return const [];
    int rank(List<MistakeItem> g) =>
        (g.first.subject == weakest ? 100000 : 0) + g.length;
    options.sort((a, b) => rank(b).compareTo(rank(a)));
    return options.first.reversed.take(10).toList();
  }

  static String summary(List<MistakeItem> items) => [
    if (items.first.chapter.isNotEmpty) items.first.chapter,
    '${items.length} من دفتر الأخطاء',
    'نحو ${items.length * 2} د',
  ].join(' • ');
  static Future<void> open(
    BuildContext context,
    List<MistakeItem> items,
  ) async {
    if (items.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _Cards(items)),
    );
  }

  static Future<void> practice(BuildContext context, String name) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('مراجعة الوزاريات')),
          body: QuestionBankGate(
            MinisterialScreen(
              initialSubject: AppConstants.iraqi6thSubjects.contains(name)
                  ? name
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class DailyReviewLink extends StatelessWidget {
  const DailyReviewLink({
    super.key,
    required this.weak,
    required this.onReturn,
  });
  final String? weak;
  final VoidCallback onReturn;
  @override
  Widget build(BuildContext context) {
    final items = DailyReview.focus(weak);
    if (items.isEmpty && weak == null) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.replay_rounded),
        title: Text(
          items.isEmpty
              ? 'تدرّب على $weak'
              : 'راجع أخطاء ${items.first.subject}',
        ),
        subtitle: Text(
          items.isEmpty ? 'أسئلة وزارية' : DailyReview.summary(items),
        ),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        onTap: () async {
          if (items.isEmpty) {
            await DailyReview.practice(context, weak!);
          } else {
            await DailyReview.open(context, items);
          }
          if (context.mounted) onReturn();
        },
      ),
    );
  }
}

class _Cards extends StatefulWidget {
  const _Cards(this.items);
  final List<MistakeItem> items;
  @override
  State<_Cards> createState() => _CardsState();
}

class _CardsState extends State<_Cards> {
  final account = MistakeNotebookService.account;
  int index = 0, correct = 0;
  bool revealed = false, busy = false;
  Future<void> _mark(bool ok) async {
    if (busy || !revealed || account != MistakeNotebookService.account) return;
    final item = widget.items[index];
    setState(() => busy = true);
    try {
      if (ok) {
        await MistakeNotebookService.recordCorrect(
          item.question,
          subject: item.subject,
          chapter: item.chapter,
        );
      } else {
        await MistakeNotebookService.recordMistake(
          subject: item.subject,
          chapter: item.chapter,
          question: item.question,
          modelAnswer: item.modelAnswer,
          userAnswer: item.userAnswer,
        );
      }
      if (mounted) {
        setState(() {
          index++;
          if (ok) correct++;
          revealed = false;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = index < widget.items.length ? widget.items[index] : null;
    return Scaffold(
      appBar: AppBar(title: const Text('مراجعة أخطائي')),
      body: SafeArea(
        child: ListView(
          key: ValueKey(index),
          padding: const EdgeInsets.all(20),
          children: [
            LinearProgressIndicator(value: index / widget.items.length),
            const SizedBox(height: 20),
            if (item != null) ...[
              Text('${item.subject} • ${index + 1} من ${widget.items.length}'),
              const SizedBox(height: 14),
              SelectableText(
                item.question,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 22),
              if (!revealed)
                FilledButton(
                  onPressed: () => setState(() => revealed = true),
                  child: const Text('أظهر الإجابة'),
                )
              else ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: SelectableText(
                      item.modelAnswer,
                      style: const TextStyle(height: 1.8, fontSize: 17),
                    ),
                  ),
                ),
                const Text(
                  'يخرج السؤال من الدفتر بعد إجابتين صحيحتين متتاليتين.',
                ),
                FilledButton(
                  onPressed: busy ? null : () => _mark(true),
                  child: const Text('أجبت صح'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => _mark(false),
                  child: const Text('أحتاج مراجعة أخرى'),
                ),
              ],
            ] else ...[
              Text(
                'انتهت المراجعة • أجبت صح عن $correct من $index',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('تم'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
