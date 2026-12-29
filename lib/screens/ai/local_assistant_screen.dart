import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/ministerial_questions_2027.dart';
import '../../services/curriculum_search.dart';
import '../../services/local_kb_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/student_exams_provider.dart';
import '../../models/exam_model.dart';

class LocalAssistantScreen extends StatefulWidget {
  const LocalAssistantScreen({super.key});
  @override
  State<LocalAssistantScreen> createState() => _LocalAssistantState();
}

class _LocalAssistantState extends State<LocalAssistantScreen> {
  final _input = TextEditingController();
  bool busy = false;
  String message = 'جرّب «شنو قانون أوم؟» أو «علّل تأثير الأيون المشترك»';
  List<MinisterialQaItem> results = [];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StudentExamsProvider>().ensureRecent(
          context.read<AuthProvider>(),
        );
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> search() async {
    final query = _input.text.trim();
    if (busy || query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      results = [];
      message = '';
    });
    try {
      final greeting = CurriculumSearch.smallTalk(query);
      if (greeting != null) {
        message = greeting;
        return;
      }
      final bank = await ensureMinisterialQuestionsLoaded();
      if (!mounted) return;
      results = await CurriculumSearch.find(query, bank);
      if (results.isNotEmpty) {
        message = 'هاي أقرب الأسئلة من منهجك. اضغط على السؤال حتى تشوف الجواب.';
        return;
      }
      final local = await LocalKbService.instance.answer(
        CurriculumSearch.clean(query),
      );
      if (local.answeredLocally && local.answer != null) {
        message = local.answer!;
      } else if (local.sources.isNotEmpty &&
          local.sources.first.coverage >= 0.5) {
        final hit = local.sources.first;
        final excerpt = LocalKbService.extractRelevantAnswer(
          hit.rawText,
          LocalKbService.extractKeywords(query),
        );
        message = 'أقرب مقطع من ${hit.subject}، صفحة ${hit.pageNum}\n$excerpt';
      } else {
        message = 'ما لكيت تطابق كافي. اكتب اسم المادة وكلمتين من السؤال، مثل «فيزياء المتسعات».';
      }
    } catch (_) {
      message = 'تعذّر فتح المنهج المحلي. جرّب البحث مرة ثانية.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<StudentExamsProvider>();
    final now = context.read<AuthProvider>().nowMs();
    if (exams.exams.any(
      (e) =>
          e.statusAt(now) == ExamStatus.open && exams.mine[e.id]?.done != true,
    )) {
      return Center(
        child: TextButton(
          onPressed: () => exams.load(context.read<AuthProvider>()),
          child: const Text(
            'يتوقف البحث أثناء الامتحان. اضغط للتحديث بعد التسليم.',
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'ابحث عن الأسئلة التي في منهجك',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const Text('بحث محلي بلا إنترنت، لا يستهلك أسئلة المساعد الأونلاين.'),
        const SizedBox(height: 14),
        TextField(
          controller: _input,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => search(),
          decoration: InputDecoration(
            hintText: 'اكتب سؤالك هنا',
            suffixIcon: IconButton(
              tooltip: 'بحث',
              onPressed: busy ? null : search,
              icon: const Icon(Icons.search),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (busy) const LinearProgressIndicator() else SelectableText(message),
        for (final item in results)
          Card(
            child: ExpansionTile(
              key: ObjectKey(item),
              title: Text(item.question),
              subtitle: Text(
                '${item.subject} • ${item.chapter} • ${item.year} ${item.round}',
              ),
              childrenPadding: const EdgeInsets.all(14),
              children: [SelectableText(item.answer)],
            ),
          ),
      ],
    );
  }
}
