part of 'study_schedule_screen.dart';

typedef _Change = ({StudyWeek week, int day});

class _Editor extends StatefulWidget {
  const _Editor({
    required this.week,
    required this.day,
    required this.original,
  });
  final StudyWeek week;
  final int day;
  final Lesson? original;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final _topic = TextEditingController(text: widget.original?.topic);
  late final _days = {widget.day};
  late String _subject = widget.original?.subject ?? studySubjects.first;
  late int _start, _end;
  late int _pause = widget.original?.pause ?? 0;
  String? _error;
  @override
  void initState() {
    super.initState();
    final original = widget.original;
    final prev = widget.week.on(widget.day).lastOrNull;
    _start =
        original?.start ??
        (prev != null && prev.freeAt <= 1375 ? prev.freeAt : 960);
    _end = original?.end ?? _start + 60;
  }

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  void _submit() {
    final old = widget.original;
    final title = _topic.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'اكتب هدف الحصة أو اسم الفصل.');
      return;
    }
    if (_days.isEmpty) {
      setState(() => _error = 'اختر يوماً واحداً على الأقل.');
      return;
    }
    if (_end - _start < 5 || _end + _pause > 1440) {
      setState(
        () => _error = 'اختر نهاية بعد البداية بخمس دقائق على الأقل، مع انتهاء الاستراحة قبل اليوم التالي.',
      );
      return;
    }
    final remaining = widget.week.lessons.where((l) => l != old).toList();
    for (final day in _days) {
      final lesson = Lesson(
        day: day,
        start: _start,
        minutes: _end - _start,
        pause: _pause,
        subject: _subject,
        topic: title,
        completedWeek:
            old != null &&
                old.day == day &&
                old.subject == _subject &&
                title == old.topic
            ? old.completedWeek
            : '',
      );
      final conflict = remaining.where(lesson.clashes).firstOrNull;
      if (conflict != null) {
        setState(
          () => _error =
              '${weekDays[day]} • يتعارض الموعد مع ${conflict.subject} من ${clockText(conflict.start)} حتى ${clockText(conflict.freeAt)} بما فيها الاستراحة.',
        );
        return;
      }
      remaining.add(lesson);
    }
    Navigator.pop<_Change>(context, (
      week: StudyWeek(remaining, advice: widget.week.advice),
      day: _days.first,
    ));
  }

  Future<void> _delete() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحصة؟'),
        content: Text('${widget.original!.subject} • ${weekDays[widget.day]}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    Navigator.pop<_Change>(context, (
      week: widget.week.replace(widget.original!),
      day: widget.day,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final edit = widget.original != null;
    return Scaffold(
      appBar: AppBar(
        title: _heading(edit ? 'تعديل الحصة' : 'إضافة حصة دراسية'),
        actions: [
          if (edit)
            IconButton(
              tooltip: 'حذف الحصة',
              onPressed: _delete,
              icon: Icon(Icons.delete_outline_rounded, color: c.no),
            ),
        ],
      ),
      body: _FormPage(
        children: [
          _panel(
            c,
            children: [
              _heading('ماذا ستدرس؟'),
              const SizedBox(height: 12),
              _subjectMenu(
                _subject,
                studySubjects,
                (v) => setState(() => _subject = v),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('lesson-topic'),
                controller: _topic,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                maxLength: 180,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.done,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                decoration: const InputDecoration(
                  labelText: 'هدف الحصة',
                  hintText: 'مثلاً، حلّ ٥ مسائل عن المتسعات',
                ),
              ),
            ],
          ),
          _panel(
            c,
            children: [
              Row(
                children: [
                  Expanded(child: _heading('وقت الحصة')),
                  if (_end > _start)
                    Text(
                      durationText(_end - _start),
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _TimeWindow(
                start: _start,
                end: _end,
                onStart: (v) => setState(() {
                  _error = null;
                  final length = math.max(5, _end - _start);
                  _start = v;
                  _end = math.min(1440, v + length);
                }),
                onEnd: (v) => setState(() {
                  _error = null;
                  _end = v;
                }),
              ),
              const SizedBox(height: 10),
              _Options(
                values: const [25, 40, 45, 50, 60, 90],
                selected: _end - _start,
                label: (v) => '$v د',
                onSelect: (v) => setState(() {
                  _error = null;
                  _end = math.min(1440, _start + v);
                }),
              ),
              const SizedBox(height: 11),
              Text('استراحة بعد الحصة', style: _detail(c)),
              _Options(
                values: const [0, 5, 10, 15, 20, 30],
                selected: _pause,
                label: (v) => v == 0 ? 'بدون' : '$v د',
                onSelect: (v) => setState(() {
                  _error = null;
                  _pause = v;
                }),
              ),
            ],
          ),
          _panel(
            c,
            children: [
              _heading('أيام الحصة'),
              const SizedBox(height: 5),
              Text(
                edit
                    ? 'لنقل الحصة ألغِ تحديد يومها واختر يوماً آخر. اختر أكثر من يوم لتكرارها.'
                    : 'اختر أكثر من يوم لتكرار الحصة في نفس الموعد.',
                style: _detail(c),
              ),
              _Days(
                selected: _days,
                onChange: () => setState(() => _error = null),
              ),
            ],
          ),
          if (_error != null) _note(_error!, c.no, Icons.error_outline),
          FilledButton.icon(
            key: const Key('save-lesson'),
            onPressed: _submit,
            icon: const Icon(Icons.check_rounded),
            label: Text(edit ? 'حفظ التعديل' : 'إضافة للجدول'),
          ),
        ],
      ),
    );
  }
}

class _FormPage extends StatelessWidget {
  const _FormPage({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final child in children)
                Padding(
                  padding: const EdgeInsets.only(bottom: 13),
                  child: child,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _subjectMenu(
  String value,
  List<String> items,
  ValueChanged<String> onChange, {
  String label = 'المادة',
}) => DropdownButtonFormField<String>(
  key: ValueKey('$label-$value'),
  initialValue: value,
  isExpanded: true,
  decoration: InputDecoration(labelText: label),
  items: [
    for (final name in items)
      DropdownMenuItem(
        value: name,
        child: Text(
          name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
  ],
  onChanged: (v) {
    if (v != null) onChange(v);
  },
);

class _TimeWindow extends StatelessWidget {
  const _TimeWindow({
    required this.start,
    required this.end,
    required this.onStart,
    required this.onEnd,
  });
  final int start, end;
  final ValueChanged<int> onStart, onEnd;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    Widget time(bool first) {
      final value = first ? start : end;
      final title = first ? 'البداية' : 'النهاية';
      return Expanded(
        child: Material(
          color: c.field,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final selected = await showTimePicker(
                context: context,
                helpText: 'وقت $title',
                initialTime: TimeOfDay(
                  hour: value ~/ 60 % 24,
                  minute: value % 60,
                ),
              );
              if (!context.mounted || selected == null) return;
              final m = selected.hour * 60 + selected.minute;
              if (first) {
                onStart(m);
              } else {
                onEnd(m == 0 ? 1440 : m);
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Column(
                children: [
                  Text(title, style: _detail(c)),
                  FittedBox(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          color: c.primary,
                          size: 16,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          value == 1440 ? 'منتصف الليل' : clockText(value),
                          style: TextStyle(
                            fontSize: 15,
                            color: c.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(children: [time(true), const SizedBox(width: 9), time(false)]);
  }
}

class _SelectPill extends StatelessWidget {
  const _SelectPill(this.label, this.selected, this.onTap, {this.tint});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? tint;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final color = tint ?? c.primary;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: c.oled ? .23 : .105)
                : c.field,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              width: 1,
              color: selected
                  ? color.withValues(alpha: .55)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: 15, color: color),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? c.text : c.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelect,
  });
  final List<int> values;
  final int selected;
  final String Function(int) label;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 7,
    children: [
      for (final v in values)
        _SelectPill(label(v), v == selected, () => onSelect(v)),
    ],
  );
}

class _Days extends StatelessWidget {
  const _Days({required this.selected, required this.onChange});
  final Set<int> selected;
  final VoidCallback onChange;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 10),
      Wrap(
        spacing: 6,
        runSpacing: 7,
        children: [
          for (final (i, name) in weekDays.indexed)
            _SelectPill(name, selected.contains(i), () {
              if (!selected.add(i)) selected.remove(i);
              onChange();
            }),
        ],
      ),
    ],
  );
}
