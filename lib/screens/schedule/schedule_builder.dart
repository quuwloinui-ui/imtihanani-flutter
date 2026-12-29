part of 'study_schedule_screen.dart';

class _BuildWeek extends StatefulWidget {
  const _BuildWeek({required this.current});
  final StudyWeek current;
  @override
  State<_BuildWeek> createState() => _BuildWeekState();
}

class _BuildWeekState extends State<_BuildWeek> {
  final _days = {0, 1, 2, 3, 4, 5};
  final _subjects = studySubjects.toSet();
  static const _balanced = 'توزيع متوازن';
  String _priority = _balanced;
  final _notes = TextEditingController();
  int _start = 16 * 60, _end = 20 * 60, _focus = 50, _pause = 10;
  bool _keep = true, _busy = false;
  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _prepare(bool ai, List<Lesson> slots) async {
    if (_busy || slots.isEmpty) return;
    FocusScope.of(context).unfocus();
    StudyWeek? suggestion;
    String notice = '';
    if (ai) {
      setState(() => _busy = true);
      try {
        final desc = _notes.text.trim();
        final result = await AiRepository.instance.generateSchedule({
          'description': desc.isEmpty
              ? 'مراجعة متدرجة مع حل أسئلة وزارية.'
              : desc,
          'subjects': _subjects.toList(),
          'slots': slots.map((l) => l.slot).toList(),
          'dailyHours':
              slots.fold<int>(0, (n, l) => n + l.minutes) / (60 * _days.length),
        });
        suggestion = onlineSuggestion(slots, result);
        if (suggestion == null) notice = 'لم تتوفر خطة ذكاء اصطناعي مطابقة. هذه معاينة محلية حسب أوقاتك وموادك فقط.';
      } catch (error) {
        notice = error is ApiException && error.statusCode == 429
            ? 'بلغت حدّ الطلبات الذكية. هذه خطة محلية، ويمكنك المحاولة لاحقاً.'
            : 'تعذّر الاتصال بالمساعد. هذه خطة محلية حسب أوقاتك وموادك فقط.';
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final merged = StudyWeek([
      if (_keep) ...widget.current.lessons,
      ...?suggestion?.lessons,
      if (suggestion == null) ...slots,
    ], advice: suggestion?.advice ?? '');
    final approved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _Preview(
          week: merged,
          smart: suggestion != null,
          notice: notice,
          kept: _keep ? widget.current.lessons : const [],
          replace: !_keep && widget.current.lessons.isNotEmpty,
        ),
      ),
    );
    if (approved == true && mounted) Navigator.pop(context, merged);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final plan = WeekBuilder(
      days: _days,
      subjects: _subjects.toList(),
      start: _start,
      end: _end,
      focus: _focus,
      pause: _pause,
      priority: _priority == _balanced ? null : _priority,
    );
    final slots = plan.generate(_keep ? widget.current : StudyWeek([]));
    final uncovered = _subjects.difference(slots.map((l) => l.subject).toSet());
    final usedDays = slots.map((l) => l.day).toSet();
    final reason = _days.isEmpty
        ? 'حدّد يوماً واحداً على الأقل.'
        : _subjects.isEmpty
        ? 'اختر المواد التي تحتاجها.'
        : _end - _start < _focus
        ? 'اختر وقت نهاية يسمح بحصة كاملة في اليوم نفسه.'
        : slots.isEmpty
        ? 'لا يوجد وقت كافٍ بين حصصك. وسّع الفترة أو قصّر الحصة.'
        : uncovered.isNotEmpty
        ? 'الوقت لا يكفي لكل المواد. أضف وقتاً أو قلّل عدد المواد.'
        : '';
    final enabled = !_busy && reason.isEmpty;
    return Scaffold(
      appBar: AppBar(title: _heading('بناء جدول أسبوعي')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: _FormPage(
          children: [
            if (widget.current.lessons.isNotEmpty)
              _panel(
                c,
                children: [
                  _heading('حصصي الحالية'),
                  const SizedBox(height: 9),
                  _Segments(
                    values: const ['املأ الفراغات', 'جدول جديد'],
                    index: _keep ? 0 : 1,
                    onSelect: (v) => setState(() => _keep = v == 0),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _keep
                        ? 'تبقى حصصك وإنجازاتك كما هي.'
                        : 'لن يُستبدل الجدول إلا بعد موافقتك في المعاينة.',
                    style: _detail(c),
                  ),
                ],
              ),
            _panel(
              c,
              children: [
                _heading('متى تكون متفرغاً؟'),
                const SizedBox(height: 12),
                _TimeWindow(
                  start: _start,
                  end: _end,
                  onStart: (v) => setState(() => _start = v),
                  onEnd: (v) => setState(() => _end = v),
                ),
                const SizedBox(height: 12),
                Text('أيام الدراسة', style: _detail(c)),
                _Days(selected: _days, onChange: () => setState(() {})),
                const SizedBox(height: 12),
                Text('مدة الحصة بالدقائق', style: _detail(c)),
                const SizedBox(height: 6),
                _Options(
                  values: const [25, 40, 50, 60, 90],
                  selected: _focus,
                  label: (v) => '$v',
                  onSelect: (v) => setState(() => _focus = v),
                ),
                const SizedBox(height: 12),
                Text('استراحة بين الحصص بالدقائق', style: _detail(c)),
                const SizedBox(height: 6),
                _Options(
                  values: const [0, 5, 10, 15, 20],
                  selected: _pause,
                  label: (v) => v == 0 ? 'بدون' : '$v',
                  onSelect: (v) => setState(() => _pause = v),
                ),
              ],
            ),
            _panel(
              c,
              children: [
                Row(
                  children: [
                    Expanded(child: _heading('موادي')),
                    TextButton(
                      onPressed: () => setState(() {
                        if (_subjects.length == studySubjects.length) {
                          _subjects.clear();
                          _priority = _balanced;
                        } else {
                          _subjects.addAll(studySubjects);
                        }
                      }),
                      child: Text(
                        _subjects.length == studySubjects.length
                            ? 'إلغاء الكل'
                            : 'تحديد الكل',
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 7,
                  children: [
                    for (final s in studySubjects)
                      _SelectPill(_shortSubject(s), _subjects.contains(s), () {
                        setState(() {
                          if (!_subjects.add(s)) {
                            _subjects.remove(s);
                            if (s == _priority) _priority = _balanced;
                          }
                        });
                      }, tint: _color(s, c)),
                  ],
                ),
                const SizedBox(height: 16),
                _subjectMenu(
                  _priority,
                  [_balanced, ..._subjects],
                  (v) => setState(() => _priority = v),
                  label: 'مادة تحتاج وقتاً أكثر',
                ),
                const SizedBox(height: 13),
                TextField(
                  controller: _notes,
                  maxLength: 550,
                  minLines: 2,
                  maxLines: 4,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'للمساعد الذكي فقط • اختياري',
                    hintText: 'عندي امتحان فيزياء الأربعاء وأحتاج أراجع المتسعات قبلها.',
                  ),
                ),
              ],
            ),
            if (reason.isNotEmpty)
              _note(reason, c.warn, Icons.error_outline_rounded)
            else
              _panel(
                c,
                children: [
                  _heading(
                    '${slots.length} حصة جديدة • ${durationText(slots.length * _focus)}',
                  ),
                  Text(
                    'على ${usedDays.length} أيام، دون وقت الراحة. نوزّع حصصاً كاملة فقط، بحد أقصى ١٠ في اليوم.',
                    style: _detail(c),
                  ),
                  if (usedDays.length < _days.length)
                    Text(
                      'لم تتسع لحصة إضافية أيام ${_days.difference(usedDays).map((d) => weekDays[d]).join('، ')}.',
                      style: _detail(c),
                    ),
                ],
              ),
            FilledButton.icon(
              key: const Key('generate-online'),
              onPressed: enabled ? () => _prepare(true, slots) : null,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                _busy ? 'جارٍ إعداد الخطة…' : 'إنشاء بالذكاء الاصطناعي',
                textAlign: TextAlign.center,
              ),
            ),
            OutlinedButton.icon(
              key: const Key('generate-local'),
              onPressed: enabled ? () => _prepare(false, slots) : null,
              icon: const Icon(Icons.offline_bolt_outlined, size: 18),
              label: const Text(
                'توزيع فوري دون إنترنت',
                textAlign: TextAlign.center,
              ),
            ),
            Text(
              'تُعرض الخطة أولاً للمراجعة. للطالب ٣ محاولات ذكية في الساعة. التوزيع المحلي لا يستهلكها.',
              style: _detail(c),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.week,
    required this.smart,
    required this.notice,
    required this.kept,
    required this.replace,
  });
  final StudyWeek week;
  final bool smart, replace;
  final String notice;
  final List<Lesson> kept;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Scaffold(
      appBar: AppBar(title: _heading('معاينة الجدول')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 6, 14, 13),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                style: _compactButton,
                child: const Text('تعديل الخيارات'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                key: const Key('accept-week'),
                style: _compactButton,
                onPressed: () => Navigator.pop(context, true),
                child: Text(replace ? 'استبدال الجدول' : 'اعتماد الجدول'),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
          children: [
            Container(
              decoration: c.panel(featured: true),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    smart ? 'خطة الذكاء الاصطناعي' : 'توزيع محلي',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: c.accent,
                    ),
                  ),
                  _heading(
                    '${week.lessons.length} حصة • ${durationText(week.minutes)}',
                  ),
                  if (week.advice.isNotEmpty)
                    Text(week.advice, style: _detail(c)),
                  if (kept.isNotEmpty)
                    Text(
                      'تشمل ${kept.length} من حصصك السابقة.',
                      style: _detail(c),
                    ),
                ],
              ),
            ),
            if (notice.isNotEmpty) ...[
              const SizedBox(height: 10),
              _note(notice, c.warn, Icons.info_outline_rounded),
            ],
            if (replace) ...[
              const SizedBox(height: 10),
              _note(
                'اعتماد هذه الخطة يستبدل الحصص السابقة وإنجازها.',
                c.no,
                Icons.warning_amber_rounded,
              ),
            ],
            for (int i = 0; i < 7; i++) ...[
              const SizedBox(height: 12),
              _panel(
                c,
                children: [
                  Row(
                    children: [
                      Expanded(child: _heading(weekDays[i])),
                      Text(
                        week.on(i).isEmpty
                            ? 'راحة'
                            : durationText(
                                week
                                    .on(i)
                                    .fold<int>(0, (s, l) => s + l.minutes),
                              ),
                        style: _detail(c),
                      ),
                    ],
                  ),
                  for (final l in week.on(i)) ...[
                    Divider(height: 21, color: c.line),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 7,
                      children: [
                        Text(
                          '${l.subject}${kept.contains(l) ? ' • سابقة' : ''}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          _range(l),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: c.accent,
                          ),
                        ),
                      ],
                    ),
                    Text(l.topic, style: _detail(c)),
                    if (l.pause > 0)
                      Text(
                        'استراحة ${l.pause} د',
                        style: TextStyle(
                          fontSize: 12,
                          color: c.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
