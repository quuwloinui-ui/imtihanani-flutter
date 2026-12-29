import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/app_log.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/ai_repository.dart';
import '../../widgets/status_tag.dart';
import 'weekly_plan.dart';

part 'schedule_views.dart';
part 'schedule_editor.dart';
part 'schedule_builder.dart';

class StudyScheduleScreen extends StatelessWidget {
  const StudyScheduleScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final code = context.select<AuthProvider, String>(
      (a) => a.user?.code ?? '',
    );
    if (code.isEmpty) {
      return const Center(child: Text('سجّل الدخول لعرض جدولك'));
    }
    return _Planner(key: ValueKey(code), code: code);
  }
}

class _Planner extends StatefulWidget {
  const _Planner({required super.key, required this.code});
  final String code;
  @override
  State<_Planner> createState() => _PlannerState();
}

class _PlannerState extends State<_Planner> with WidgetsBindingObserver {
  String get _key => 'study_schedule_v2:${widget.code}';
  StudyWeek? _week, _undo;
  bool _error = false, _writing = false;
  late DateTime _now;
  late int _day;
  int _tab = 1;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _day = dayIndex(_now);
    WidgetsBinding.instance.addObserver(this);
    _tick();
    _load();
  }

  void _tick() {
    _timer?.cancel();
    final now = DateTime.now();
    if (now.minute != _now.minute ||
        now.hour != _now.hour ||
        now.day != _now.day ||
        weekId(now) != weekId(_now)) {
      setState(() {
        if (_day == dayIndex(_now)) _day = dayIndex(now);
        _now = now;
      });
    }
    _timer = Timer(Duration(seconds: 60 - now.second), _tick);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tick();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // v1 had no owner. Never disclose an unassigned device plan on login.
      final raw = prefs.getString(_key);
      final week = raw == null ? StudyWeek([]) : StudyWeek.decode(raw);
      if (mounted) {
        setState(() {
          _week = week;
          _error = false;
        });
      }
    } catch (e, st) {
      AppLog.error('schedule.read', e, st);
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _commit(
    StudyWeek next, {
    bool undo = false,
    int? showDay,
    bool overview = false,
  }) async {
    if (_writing || !mounted) return;
    setState(() => _writing = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || context.read<AuthProvider>().user?.code != widget.code) {
        return;
      }
      if (!await prefs.setString(_key, next.encode())) {
        throw StateError('Local save failed');
      }
      if (!mounted) return;
      setState(() {
        _undo = undo ? null : _week;
        _week = next;
        if (showDay != null) {
          _day = showDay;
          _tab = 0;
        }
        if (overview) _tab = 1;
      });
    } catch (e, st) {
      AppLog.error('schedule.write', e, st);
      if (mounted) {
        showAppToast(
          context,
          'لم يُحفظ التعديل. تحقق من مساحة الجهاز وحاول مجدداً.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _edit([Lesson? original]) async {
    if (_writing) return;
    final change = await Navigator.push<_Change>(
      context,
      MaterialPageRoute(
        builder: (_) => _Editor(
          week: _week!,
          day: original?.day ?? _day,
          original: original,
        ),
      ),
    );
    if (change != null && mounted) {
      await _commit(change.week, showDay: change.day);
    }
  }

  Future<void> _buildWeek() async {
    if (_writing) return;
    final result = await Navigator.push<StudyWeek>(
      context,
      MaterialPageRoute(builder: (_) => _BuildWeek(current: _week!)),
    );
    if (result != null && mounted) await _commit(result, overview: true);
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _week!.asText()));
      if (mounted) showAppToast(context, 'نُسخ جدول الأسبوع');
    } catch (e, st) {
      AppLog.error('schedule.copy', e, st);
      if (mounted) {
        showAppToast(
          context,
          'تعذّر النسخ، تحقّق من إذن الحافظة',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final w = _week;
    if (_error) {
      return Center(
        child: TextButton(
          onPressed: _load,
          child: const Text('تعذّر فتح جدولك • أعد المحاولة'),
        ),
      );
    }
    if (w == null) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    final empty = w.lessons.isEmpty;
    return IgnorePointer(
      ignoring: _writing,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
        children: [
          _Summary(week: w, now: _now),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('plan-smart'),
                  onPressed: _buildWeek,
                  style: _compactButton,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('إنشاء ذكي'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('plan-manual'),
                  onPressed: () => _edit(),
                  style: _compactButton.copyWith(
                    backgroundColor: WidgetStatePropertyAll(c.surface),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('إضافة يدوية'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (empty) ...[
            _panel(
              c,
              children: [
                _heading('كيف تحب ترتّب أسبوعك؟'),
                const SizedBox(height: 8),
                _ChoiceRow(
                  icon: Icons.edit_calendar_outlined,
                  color: c.primary,
                  title: 'أعرف أوقات دراستي',
                  subtitle: 'حدّد المادة والوقت، وكرّر الحصة على أيام تختارها.',
                  onTap: () => _edit(),
                ),
                Divider(height: 16, color: c.line),
                _ChoiceRow(
                  icon: Icons.auto_awesome_outlined,
                  color: c.accent,
                  title: 'أريد خطة تناسب وقتي',
                  subtitle: 'وزّع المواد والاستراحات تلقائياً، وراجع الجدول قبل حفظه.',
                  onTap: _buildWeek,
                ),
              ],
            ),
          ] else ...[
            _Segments(
              values: const ['اليوم', 'الأسبوع', 'الإنجاز'],
              index: _tab,
              onSelect: (v) => setState(() => _tab = v),
            ),
            const SizedBox(height: 14),
            if (_tab == 1)
              _WeekTable(
                key: ObjectKey(w),
                week: w,
                now: _now,
                onEdit: _edit,
                onDay: (i) => setState(() {
                  _day = i;
                  _tab = 0;
                }),
              ),
            if (_tab == 0)
              _DayAgenda(
                week: w,
                day: _day,
                now: _now,
                onDay: (day) => setState(() => _day = day),
                onEdit: _edit,
                onAdd: () => _edit(),
                onDone: (l) => _commit(w.replace(l, l.toggle(_now))),
              ),
            if (_tab == 2) _Totals(week: w, now: _now),
            if (w.advice.isNotEmpty) ...[
              const SizedBox(height: 12),
              _note(w.advice, c.accent, Icons.tips_and_updates_outlined),
            ],
          ],
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (!empty)
                TextButton.icon(
                  onPressed: _copy,
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('نسخ الجدول'),
                ),
              if (_undo != null)
                TextButton.icon(
                  onPressed: () => _commit(_undo!, undo: true),
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('تراجع'),
                ),
            ],
          ),
          Text(
            'يتكرر الجدول أسبوعياً ويبدأ حساب الإنجاز من جديد كل سبت. يُحفظ على هذا الجهاز لحسابك.',
            textAlign: TextAlign.center,
            style: _detail(c),
          ),
        ],
      ),
    );
  }
}

final _compactButton = FilledButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
  minimumSize: const Size(0, 46),
  textStyle: const TextStyle(
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w800,
    fontSize: 13,
  ),
);
TextStyle _detail(AppThemeColors c) => TextStyle(
  fontSize: 12.5,
  fontWeight: FontWeight.w600,
  color: c.muted,
  height: 1.6,
);
Widget _heading(String text) => Text(
  text,
  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
);
Widget _panel(AppThemeColors c, {required List<Widget> children}) => Container(
  decoration: c.panel(),
  padding: const EdgeInsets.all(16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: children,
  ),
);
Widget _note(String text, Color color, IconData icon) => Container(
  padding: const EdgeInsets.all(13),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(17),
    color: color.withValues(alpha: .11),
  ),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 19, color: color),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
            height: 1.55,
          ),
        ),
      ),
    ],
  ),
);

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            c.tileIcon(icon, color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  Text(subtitle, style: _detail(c)),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              textDirection: TextDirection.ltr,
              color: c.faint,
            ),
          ],
        ),
      ),
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments({
    required this.values,
    required this.index,
    required this.onSelect,
  });
  final List<String> values;
  final int index;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.oled ? c.field : c.line,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (i, label) in values.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: index == i,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 170),
                      alignment: Alignment.center,
                      constraints: const BoxConstraints(minHeight: 39),
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 2,
                      ),
                      decoration: BoxDecoration(
                        color: index == i ? c.surface : null,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: index == i ? c.text : c.muted,
                          fontSize: 13,
                          fontWeight: index == i
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
