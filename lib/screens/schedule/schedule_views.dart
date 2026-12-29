part of 'study_schedule_screen.dart';

String _shortSubject(String s) =>
    const {
      'اللغة العربية': 'العربية',
      'اللغة الإنكليزية': 'الإنكليزية',
      'التربية الإسلامية': 'الإسلامية',
    }[s] ??
    s;
Color _color(String subject, AppThemeColors c) {
  final colors = [
    c.ok,
    c.no,
    c.files,
    c.primary,
    c.accent,
    c.warn,
    const Color(0xff1ab59f),
  ];
  return colors[studySubjects.indexOf(subject)];
}

String _hour(int n) =>
    '${(n ~/ 60).toString().padLeft(2, '0')}:${(n % 60).toString().padLeft(2, '0')}';
String _range(Lesson l) => '${_hour(l.start)} – ${_hour(l.end)}';
String _date(int i, DateTime now) {
  final sat = weekStart(now);
  final date = DateTime(sat.year, sat.month, sat.day + i);
  return '${date.day}/${date.month}';
}

class _Summary extends StatelessWidget {
  const _Summary({required this.week, required this.now});
  final StudyWeek week;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final n = week.lessons.length;
    final done = week.lessons.where((l) => l.done(now)).length;
    final ratio = n == 0 ? 0.0 : done / n;
    final at = now.hour * 60 + now.minute;
    final next = week
        .on(dayIndex(now))
        .where((l) => !l.done(now) && l.end > at)
        .firstOrNull;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: c.panel(featured: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'السبت ${_date(0, now)}  –  الجمعة ${_date(6, now)}',
                      style: _detail(c),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      n == 0 ? 'خطّط لأسبوعك' : durationText(week.minutes),
                      style: TextStyle(
                        fontSize: n == 0 ? 21 : 25,
                        color: c.text,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      n == 0
                          ? 'اختر أيامك وموادك ووقت فراغك.'
                          : 'أنجزت $done من $n حصة',
                      style: _detail(c),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (n > 0)
                SizedBox.square(
                  dimension: 74,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: ratio,
                        strokeWidth: 7,
                        backgroundColor: c.primarySoft,
                        strokeCap: StrokeCap.round,
                        color: ratio == 1 ? c.ok : c.primary,
                      ),
                      Center(
                        child: FittedBox(
                          child: Text(
                            '${(ratio * 100).round()}%',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: c.text,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Transform.rotate(
                  angle: -.09,
                  child: Container(
                    width: 68,
                    height: 74,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: c.surface,
                      boxShadow: c.shadows,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          weekDays[dayIndex(now)],
                          style: TextStyle(
                            color: c.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${now.day}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: c.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 13),
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: .82),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 9,
                  horizontal: 11,
                ),
                child: Row(
                  children: [
                    Icon(Icons.schedule_rounded, color: c.primary, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${next.start <= at ? 'الآن' : 'التالية'} • ${next.subject}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      clockText(next.start),
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeekTable extends StatefulWidget {
  const _WeekTable({
    super.key,
    required this.week,
    required this.now,
    required this.onEdit,
    required this.onDay,
  });
  final StudyWeek week;
  final DateTime now;
  final ValueChanged<Lesson> onEdit;
  final ValueChanged<int> onDay;
  @override
  State<_WeekTable> createState() => _WeekTableState();
}

class _WeekTableState extends State<_WeekTable> {
  final _controller = PageController(keepPage: false);
  int _page = 0;
  DateTime get now => widget.now;
  StudyWeek get week => widget.week;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final rows = List.generate(7, week.on);
    final columns = rows.map((r) => r.length).reduce(math.max);
    final scale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(13) / 13,
    );
    final height = 66.0 * scale;
    const rail = 66.0;
    return Container(
      decoration: c.panel(),
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 14),
      child: LayoutBuilder(
        builder: (context, box) {
          final perPage = ((box.maxWidth - rail) / (99 * scale)).floor().clamp(
            1,
            columns,
          );
          final count = (columns / perPage).ceil();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: 5),
                  Expanded(child: _heading('جدول الأسبوع')),
                  if (count > 1) ...[
                    IconButton(
                      tooltip: 'الحصص السابقة',
                      onPressed: _page > 0
                          ? () => _controller.previousPage(
                              duration: const Duration(milliseconds: 230),
                              curve: Curves.easeOut,
                            )
                          : null,
                      icon: const Icon(
                        Icons.chevron_right_rounded,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                    Text(
                      '${math.min(_page + 1, count)} / $count',
                      textDirection: TextDirection.ltr,
                      style: _detail(c),
                    ),
                    IconButton(
                      tooltip: 'الحصص التالية',
                      onPressed: _page + 1 < count
                          ? () => _controller.nextPage(
                              duration: const Duration(milliseconds: 230),
                              curve: Curves.easeOut,
                            )
                          : null,
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                  ] else
                    const SizedBox(height: 44),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: rail,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 32,
                          child: Center(
                            child: FittedBox(
                              child: Text('اليوم', style: _detail(c)),
                            ),
                          ),
                        ),
                        for (int i = 0; i < 7; i++)
                          SizedBox(
                            height: height,
                            child: InkWell(
                              onTap: () => widget.onDay(i),
                              child: Container(
                                alignment: Alignment.center,
                                margin: const EdgeInsets.symmetric(vertical: 3),
                                decoration: BoxDecoration(
                                  color: i == dayIndex(now)
                                      ? c.primarySoft
                                      : null,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    FittedBox(
                                      child: Text(
                                        weekDays[i],
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: i == dayIndex(now)
                                              ? c.primary
                                              : c.text,
                                        ),
                                      ),
                                    ),
                                    FittedBox(
                                      child: Text(
                                        _date(i, now),
                                        textDirection: TextDirection.ltr,
                                        style: _detail(c),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 32 + height * 7,
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: count,
                        onPageChanged: (page) => setState(() => _page = page),
                        itemBuilder: (context, page) {
                          final indices = List.generate(
                            math.min(perPage, columns - page * perPage),
                            (k) => page * perPage + k,
                          );
                          return Column(
                            children: [
                              SizedBox(
                                height: 32,
                                child: Row(
                                  children: [
                                    for (final i in indices)
                                      Expanded(
                                        child: Center(
                                          child: FittedBox(
                                            child: Text(
                                              'الحصة ${i + 1}',
                                              style: _detail(c),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              for (final (i, row) in rows.indexed)
                                SizedBox(
                                  height: height,
                                  child: row.isEmpty
                                      ? InkWell(
                                          onTap: () => widget.onDay(i),
                                          child: Container(
                                            alignment: Alignment.center,
                                            margin: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: c.bg,
                                              borderRadius:
                                                  BorderRadius.circular(13),
                                            ),
                                            child: Text(
                                              'يوم راحة',
                                              style: _detail(c),
                                            ),
                                          ),
                                        )
                                      : Row(
                                          children: [
                                            for (final j in indices)
                                              Expanded(
                                                child: j >= row.length
                                                    ? Center(
                                                        child: Text(
                                                          '—',
                                                          style: _detail(c),
                                                        ),
                                                      )
                                                    : _cell(row[j], c),
                                              ),
                                          ],
                                        ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'اضغط على اليوم لتفاصيله أو على الحصة لتعديلها.',
                style: _detail(c),
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(Lesson l, AppThemeColors c) {
    final tint = _color(l.subject, c);
    return InkWell(
      onTap: () => widget.onEdit(l),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: c.oled ? .19 : .095),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    l.done(now) ? Icons.check_circle_rounded : Icons.circle,
                    size: l.done(now) ? 15 : 7,
                    color: l.done(now) ? c.ok : tint,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _shortSubject(l.subject),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            FittedBox(
              child: Text(
                _range(l),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 11.5,
                  color: c.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayAgenda extends StatelessWidget {
  const _DayAgenda({
    required this.week,
    required this.day,
    required this.now,
    required this.onEdit,
    required this.onDay,
    required this.onDone,
    required this.onAdd,
  });
  final StudyWeek week;
  final int day;
  final DateTime now;
  final ValueChanged<int> onDay;
  final ValueChanged<Lesson> onEdit, onDone;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final rows = week.on(day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (int i = 0; i < 7; i++)
              Expanded(
                child: Semantics(
                  selected: day == i,
                  button: true,
                  label: weekDays[i],
                  child: InkWell(
                    onTap: () => onDay(i),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 2,
                      ),
                      decoration: BoxDecoration(
                        color: i == day ? c.primary : c.surface,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Column(
                        children: [
                          FittedBox(
                            child: Text(
                              weekDays[i].replaceFirst('ال', ''),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 11.5,
                                color: i == day ? c.onPrimary : c.muted,
                              ),
                            ),
                          ),
                          FittedBox(
                            child: Text(
                              _date(i, now).split('/').first,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: i == day ? c.onPrimary : c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            Expanded(child: _heading('حصص ${weekDays[day]}')),
            Text(
              durationText(rows.fold<int>(0, (s, l) => s + l.minutes)),
              style: _detail(c),
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (rows.isEmpty)
          _panel(
            c,
            children: [
              Center(child: Text('هذا اليوم متاح لك.', style: _detail(c))),
            ],
          ),
        for (final l in rows) ...[
          _lesson(l, c),
          if (l.pause > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  Icon(Icons.coffee_outlined, size: 17, color: c.muted),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'استراحة ${l.pause} د • حتى ${clockText(l.freeAt)}',
                      style: _detail(c),
                    ),
                  ),
                ],
              ),
            )
          else
            const SizedBox(height: 10),
        ],
        TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text('إضافة حصة ${weekDays[day]}'),
        ),
      ],
    );
  }

  Widget _lesson(Lesson l, AppThemeColors c) {
    final tint = _color(l.subject, c);
    final done = l.done(now);
    return Container(
      decoration: c.panel(),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => onEdit(l),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(13, 14, 2, 14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Column(
                        children: [
                          FittedBox(
                            child: Text(
                              clockText(l.start),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          FittedBox(
                            child: Text(clockText(l.end), style: _detail(c)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 3,
                      height: 46,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.subject,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          Text(l.topic, style: _detail(c)),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 14,
                                color: c.muted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'تعديل • ${durationText(l.minutes)}',
                                  style: _detail(c),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: () => onDone(l),
            tooltip: done ? 'إلغاء الإنجاز' : 'أنجزت الحصة',
            icon: Icon(
              done
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 27,
              color: done ? c.ok : c.faint,
            ),
          ),
          const SizedBox(width: 3),
        ],
      ),
    );
  }
}

class _Totals extends StatefulWidget {
  const _Totals({required this.week, required this.now});
  final StudyWeek week;
  final DateTime now;
  @override
  State<_Totals> createState() => _TotalsState();
}

class _TotalsState extends State<_Totals> {
  int _mode = 0;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final byDay = _mode == 1;
    final lessons = widget.week.lessons;
    final done = lessons
        .where((l) => l.done(widget.now))
        .fold<int>(0, (s, l) => s + l.minutes);
    final groups = <String, List<Lesson>>{
      for (final name in byDay ? weekDays : studySubjects)
        name: lessons
            .where((l) => (byDay ? weekDays[l.day] : l.subject) == name)
            .toList(),
    };
    return _panel(
      c,
      children: [
        _heading(
          'أنجزت ${durationText(done)} من ${durationText(widget.week.minutes)}',
        ),
        const SizedBox(height: 12),
        _Segments(
          values: const ['المواد', 'الأيام'],
          index: _mode,
          onSelect: (v) => setState(() => _mode = v),
        ),
        for (final row in groups.entries)
          if (row.value.isNotEmpty) ...[
            const SizedBox(height: 15),
            _bar(row.key, row.value, c, byDay),
          ],
        const SizedBox(height: 16),
        Text(
          'يُحسب الإنجاز من مدة الحصص التي علّمتها كمكتملة، دون الاستراحات.',
          style: _detail(c),
        ),
      ],
    );
  }

  Widget _bar(String name, List<Lesson> rows, AppThemeColors c, bool byDay) {
    final planned = rows.fold<int>(0, (s, l) => s + l.minutes);
    final done = rows.fold<int>(
      0,
      (s, l) => s + (l.done(widget.now) ? l.minutes : 0),
    );
    final color = byDay ? c.primary : _color(name, c);
    return Column(
      children: [
        Row(
          children: [
            Container(
              height: 9,
              width: 9,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Flexible(
              child: Text(
                '${durationText(done)} من ${durationText(planned)}',
                style: _detail(c),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        LinearProgressIndicator(
          value: done / planned,
          color: color,
          backgroundColor: color.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(9),
          minHeight: 7,
        ),
      ],
    );
  }
}
