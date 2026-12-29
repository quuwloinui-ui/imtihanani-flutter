import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/ministerial_questions_2027.dart';
import 'paper_plan.dart';
import 'paper_preview.dart';
import 'practice_paper.dart';

class PaperSettings {
  PaperSettings(this.subject);
  String subject;
  String branch = 'العلمي';
  String kind = 'وزاري شامل';
  String duration = 'ثلاث ساعات';
  BranchPattern pattern = BranchPattern.mixed;
  int questions = 6;
  int requiredCount = 5;
  int marks = 20;
  Set<String> chapters = {};
  Set<String> topics = {};
  void selectSubject(String value) {
    if (value == subject) return;
    subject = value;
    chapters.clear();
    topics.clear();
  }
}

class PaperGenerator extends StatefulWidget {
  const PaperGenerator({
    super.key,
    required this.settings,
    required this.pool,
    required this.onSubject,
    required this.loading,
    required this.onRetry,
  });
  final PaperSettings settings;
  final List<MinisterialQaItem> pool;
  final ValueChanged<String> onSubject;
  final bool loading;
  final VoidCallback onRetry;
  @override
  State<PaperGenerator> createState() => _PaperGeneratorState();
}

class _PaperGeneratorState extends State<PaperGenerator> {
  PaperSettings get s => widget.settings;
  ColorScheme get c => Theme.of(context).colorScheme;
  late List<String> _chapters, _topics;
  late PaperBank _bank;
  bool _details = false;
  @override
  void initState() {
    super.initState();
    _filter();
  }

  @override
  void didUpdateWidget(PaperGenerator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pool != widget.pool ||
        oldWidget.settings != widget.settings) {
      _filter();
    }
  }

  void _filter() {
    final rows = widget.pool.where((q) => q.subject == s.subject);
    _chapters = rows
        .map((q) => q.chapter)
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList();
    _topics = rows
        .where((q) => s.chapters.isEmpty || s.chapters.contains(q.chapter))
        .map((q) => q.topic)
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList();
    _bank = PaperBank(widget.pool, s.subject, s.chapters, s.topics);
  }

  Future<void> _choose({required bool chapters}) async {
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      builder: (_) => _ScopePicker(
        title: chapters ? 'الفصول' : 'المواضيع',
        choices: chapters ? _chapters : _topics,
        initial: chapters ? s.chapters : s.topics,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (chapters) {
        if (s.chapters.length != result.length ||
            !s.chapters.containsAll(result)) {
          s.chapters = result;
          s.topics.clear();
        }
      } else {
        s.topics = result;
      }
      _filter();
    });
  }

  void _generate() {
    final bank = _bank;
    PaperDocument create() => PaperDocument(
      subject: s.subject,
      branch: s.branch,
      kind: s.kind,
      time: s.duration,
      count: s.requiredCount,
      marks: s.marks,
      sections: bank.generate(
        questions: s.questions,
        marks: s.marks,
        pattern: s.pattern,
      ),
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PaperPreview(create: create)),
    );
  }

  Widget _card(List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 13),
    padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
    decoration: BoxDecoration(
      color: c.surface,
      borderRadius: BorderRadius.circular(23),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _line() => Divider(height: 1, thickness: .5, color: c.outlineVariant);
  Widget _title(String value) => Text(
    value,
    style: TextStyle(
      color: c.onSurface,
      fontWeight: FontWeight.w800,
      fontSize: 15,
    ),
  );

  Widget _field(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> change,
  ) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        isExpanded: true,
        value: value,
        dropdownColor: c.surface,
        borderRadius: BorderRadius.circular(18),
        menuMaxHeight: 364,
        icon: Icon(Icons.unfold_more_rounded, color: c.primary, size: 20),
        items: [
          for (final v in options)
            DropdownMenuItem<String>(
              value: v,
              child: Text(
                v,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: c.onSurface,
                ),
              ),
            ),
        ],
        selectedItemBuilder: (_) => [
          for (final v in options)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: Text(
                      v,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
        ],
        onChanged: (v) {
          if (v != null && value != v) change(v);
        },
      ),
    );
  }

  Widget _scope(bool chapters) {
    final chosen = chapters ? s.chapters : s.topics;
    final label = chapters ? 'الفصول' : 'المواضيع';
    final color = chapters
        ? c.primary
        : Theme.of(context).brightness == Brightness.dark
        ? const Color(0xffa49aff)
        : const Color(0xff5856d6);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _choose(chapters: chapters),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                chapters
                    ? Icons.menu_book_rounded
                    : Icons.format_list_bulleted_rounded,
                color: color,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: _title(label)),
            Flexible(
              flex: 2,
              child: Text(
                chosen.isEmpty
                    ? 'كل $label'
                    : chosen.length == 1
                    ? chosen.first
                    : '${chosen.length} محدّدة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              color: c.outline,
              size: 20,
              textDirection: TextDirection.ltr,
            ),
          ],
        ),
      ),
    );
  }

  Widget _counter(
    String label,
    int value,
    int min,
    int max,
    ValueChanged<int> change,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: c.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          onPressed: value == min ? null : () => change(value - 1),
          icon: const Icon(Icons.remove_circle_outline_rounded),
          tooltip: 'تقليل $label',
          color: c.primary,
        ),
        SizedBox(
          width: 25,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        IconButton(
          onPressed: value == max ? null : () => change(value + 1),
          icon: const Icon(Icons.add_circle_outline_rounded),
          tooltip: 'زيادة $label',
          color: c.primary,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final min = s.pattern.requiredItems(s.questions);
    final enough = _bank.size >= min;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      key: const PageStorageKey('paper-settings'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(17, 16, 17, 16),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: dark
                  ? const [Color(0xff15293f), Color(0xff1c1c2c)]
                  : const [Color(0xffdeedff), Color(0xfff0edff)],
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ورقة ${s.subject}',
                      style: TextStyle(
                        color: c.onSurface,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.questions} أسئلة  •  أجب عن ${s.requiredCount}  •  ${s.marks * s.requiredCount} درجة',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.kind}  ·  ${s.duration}',
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const _PaperIcon(),
            ],
          ),
        ),
        _card([
          _field(
            'المادة',
            s.subject,
            AppConstants.iraqi6thSubjects,
            widget.onSubject,
          ),
          _line(),
          _field('الفرع', s.branch, const [
            'العلمي',
            'الأدبي',
          ], (v) => setState(() => s.branch = v)),
          _line(),
          _field('الامتحان', s.kind, const [
            'شهري',
            'فصلي',
            'نصف السنة',
            'وزاري شامل',
          ], (v) => setState(() => s.kind = v)),
        ]),
        _card([_scope(true), _line(), _scope(false)]),
        _card([
          const SizedBox(height: 4),
          _title('فروع كل سؤال'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                for (final p in BranchPattern.values)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => s.pattern = p),
                      borderRadius: BorderRadius.circular(12),
                      child: Semantics(
                        selected: p == s.pattern,
                        button: true,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            vertical: 11,
                            horizontal: 2,
                          ),
                          decoration: BoxDecoration(
                            color: p == s.pattern
                                ? c.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            p.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: p == s.pattern
                                  ? c.primary
                                  : c.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            s.pattern == BranchPattern.mixed
                ? 'فرعان أو ثلاثة بحسب المتاح، ومجموعها ${s.marks} درجة.'
                : 'يُوزّع مجموع السؤال ( ${s.marks} درجة ) على الفروع.',
            style: TextStyle(
              fontSize: 12,
              color: c.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          _line(),
          InkWell(
            onTap: () => setState(() => _details = !_details),
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 5),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 20, color: c.primary),
                  const SizedBox(width: 9),
                  Expanded(child: _title('العدد والدرجات والوقت')),
                  Icon(
                    _details
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: c.outline,
                  ),
                ],
              ),
            ),
          ),
          if (_details) ...[
            _counter(
              'عدد الأسئلة',
              s.questions,
              2,
              8,
              (v) => setState(() {
                s.questions = v;
                if (s.requiredCount > v) s.requiredCount = v;
              }),
            ),
            _line(),
            _counter(
              'المطلوب حلّه',
              s.requiredCount,
              1,
              s.questions,
              (v) => setState(() => s.requiredCount = v),
            ),
            _line(),
            _field('درجة السؤال', '${s.marks}', const [
              '10',
              '20',
              '25',
            ], (v) => setState(() => s.marks = int.parse(v))),
            _line(),
            _field('الوقت', s.duration, const [
              'ساعة',
              'ساعة ونصف',
              'ساعتان',
              'ثلاث ساعات',
            ], (v) => setState(() => s.duration = v)),
          ],
        ]),
        if (!enough) ...[
          Text(
            widget.loading
                ? 'جارٍ تجهيز الأسئلة…'
                : 'المتاح ${_bank.size} من أصل $min مطلوبة. وسّع نطاق الاختيار أو قلّل العدد.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: widget.loading ? c.onSurfaceVariant : c.error,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          if (!widget.loading && widget.pool.isEmpty)
            TextButton(
              onPressed: widget.onRetry,
              child: const Text('إعادة المحاولة'),
            ),
          const SizedBox(height: 10),
        ],
        FilledButton.icon(
          onPressed: enough ? _generate : null,
          icon: const Icon(Icons.description_outlined, size: 21),
          label: const Text('أنشئ ورقة الامتحان الآن'),
        ),
      ],
    );
  }
}

class _PaperIcon extends StatelessWidget {
  const _PaperIcon();
  @override
  Widget build(BuildContext context) {
    const blue = Color(0xff2062cb);
    return Transform.rotate(
      angle: -.12,
      child: Container(
        height: 78,
        width: 61,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(9),
          boxShadow: const [
            BoxShadow(
              blurRadius: 12,
              color: Color(0x132461b1),
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.school_rounded, size: 18, color: blue),
            const Spacer(),
            for (final width in [42.0, 33.0, 38.0, 26.0]) ...[
              Container(
                width: width,
                height: 3,
                color: const Color(0xffbfcef0),
              ),
              const SizedBox(height: 5),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScopePicker extends StatefulWidget {
  const _ScopePicker({
    required this.title,
    required this.choices,
    required this.initial,
  });
  final String title;
  final List<String> choices;
  final Set<String> initial;
  @override
  State<_ScopePicker> createState() => _ScopePickerState();
}

class _ScopePickerState extends State<_ScopePicker> {
  late final selected = {...widget.initial};
  String filter = '';
  @override
  Widget build(BuildContext context) {
    final items = widget.choices
        .where((s) => s.toLowerCase().contains(filter))
        .toList();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: .84,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(selected.clear),
                        child: const Text('اختيار الكل'),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: 'إغلاق',
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  if (widget.choices.length > 7)
                    TextField(
                      onChanged: (s) =>
                          setState(() => filter = s.trim().toLowerCase()),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: 'ابحث في ${widget.title}',
                      ),
                    ),
                  Expanded(
                    child: items.isEmpty
                        ? const Center(child: Text('لا توجد نتائج'))
                        : ListView.builder(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            itemCount: items.length,
                            itemBuilder: (ctx, i) {
                              final value = items[i];
                              return CheckboxListTile(
                                value: selected.contains(value),
                                title: Text(
                                  value,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onChanged: (on) => setState(() {
                                  if (on == true) {
                                    selected.add(value);
                                  } else {
                                    selected.remove(value);
                                  }
                                }),
                              );
                            },
                          ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, selected),
                    child: Text(
                      selected.isEmpty
                          ? 'تطبيق الكل'
                          : 'تطبيق ( ${selected.length} )',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
