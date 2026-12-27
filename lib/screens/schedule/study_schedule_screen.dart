import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../repositories/ai_repository.dart';
import '../../widgets/status_tag.dart';

class StudyScheduleScreen extends StatefulWidget {
  const StudyScheduleScreen({super.key});

  @override
  State<StudyScheduleScreen> createState() => _StudyScheduleScreenState();
}

class _StudyScheduleScreenState extends State<StudyScheduleScreen> {
  static const _prefsKey = 'study_schedule_v1';
  static const _days = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  bool _aiMode = true;
  bool _chartByDay = true;
  bool _generating = false;
  double _dailyHours = 6;
  String _selectedDay = 'السبت';
  String _advice = '';

  final _situationCtrl = TextEditingController();
  final _manualTopicCtrl = TextEditingController();
  final _manualTimeCtrl = TextEditingController(text: '04:00 م');
  String _manualSubject = AppConstants.iraqi6thSubjects.first;
  String _manualDay = 'السبت';
  double _manualHours = 1.5;

  final List<_ScheduleBlock> _blocks = [];

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _situationCtrl.dispose();
    _manualTopicCtrl.dispose();
    _manualTimeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        _seedDefault();
        return;
      }
      final data = jsonDecode(raw);
      if (data is Map) {
        final list = (data['blocks'] as List?) ?? [];
        if (!mounted) return;
        setState(() {
          _blocks
            ..clear()
            ..addAll(
              list.whereType<Map>().map(
                (e) => _ScheduleBlock.fromJson(Map<String, dynamic>.from(e)),
              ),
            );
          _advice = (data['advice'] ?? '').toString();
        });
      }
    } catch (_) {
      _seedDefault();
    }
  }

  void _seedDefault() {
    setState(() {
      _blocks
        ..clear()
        ..addAll([
          _ScheduleBlock(
            id: 'b1',
            day: 'السبت',
            subject: 'الفيزياء',
            topic: 'المتسعات — مسائل العازل',
            time: '04:00 م',
            hours: 2.0,
          ),
          _ScheduleBlock(
            id: 'b2',
            day: 'السبت',
            subject: 'اللغة العربية',
            topic: 'الاستفهام + الأدب',
            time: '07:00 م',
            hours: 1.5,
          ),
          _ScheduleBlock(
            id: 'b3',
            day: 'الأحد',
            subject: 'الرياضيات',
            topic: 'الأعداد المركبة ومبرهنة ديموافر',
            time: '04:00 م',
            hours: 2.5,
          ),
          _ScheduleBlock(
            id: 'b4',
            day: 'الاثنين',
            subject: 'الكيمياء',
            topic: 'الثرموداينمك — هيس وكبس',
            time: '05:00 م',
            hours: 2.0,
          ),
          _ScheduleBlock(
            id: 'b5',
            day: 'الثلاثاء',
            subject: 'الأحياء',
            topic: 'الخلية والانقسامات',
            time: '04:30 م',
            hours: 2.0,
          ),
          _ScheduleBlock(
            id: 'b6',
            day: 'الأربعاء',
            subject: 'اللغة الإنكليزية',
            topic: 'Unit 1 & Grammar',
            time: '05:00 م',
            hours: 1.5,
          ),
          _ScheduleBlock(
            id: 'b7',
            day: 'الخميس',
            subject: 'التربية الإسلامية',
            topic: 'أحكام التلاوة والسور',
            time: '04:00 م',
            hours: 1.0,
          ),
          _ScheduleBlock(
            id: 'b8',
            day: 'الجمعة',
            subject: 'الرياضيات',
            topic: 'مراجعة أسبوعية وحل وزاريات',
            time: '03:00 م',
            hours: 2.0,
          ),
        ]);
    });
  }

  Future<void> _saveLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'advice': _advice,
          'blocks': _blocks.map((b) => b.toJson()).toList(),
        }),
      );
    } catch (error, stack) {
      AppLog.error('study_schedule_screen', error, stack);
    }
  }

  Future<void> _generateAiSchedule() async {
    final desc = _situationCtrl.text.trim();
    if (desc.isEmpty) {
      showAppToast(
        context,
        'اشرح وضعك الدراسي أولاً (مثلاً: متأخر بالفيزياء وأريد مراجعة)',
        isError: true,
      );
      return;
    }
    setState(() => _generating = true);
    try {
      final res = await AiRepository.instance.generateSchedule({
        'description': desc,
        'dailyHours': _dailyHours.round(),
        'subjects': AppConstants.iraqi6thSubjects,
      });
      if (!mounted) return;
      final daysList = (res['days'] as List?) ?? [];
      final newBlocks = <_ScheduleBlock>[];
      int idx = 0;
      for (final d in daysList) {
        if (d is! Map) continue;
        final dayName = (d['day'] ?? 'السبت').toString();
        final blocks = (d['blocks'] as List?) ?? [];
        for (final b in blocks) {
          if (b is! Map) continue;
          newBlocks.add(
            _ScheduleBlock(
              id: 'ai_${DateTime.now().millisecondsSinceEpoch}_${idx++}',
              day: dayName,
              subject: (b['subject'] ?? 'الفيزياء').toString(),
              topic: (b['topic'] ?? 'مراجعة').toString(),
              time: (b['time'] ?? '04:00 م').toString(),
              hours: (b['hours'] as num?)?.toDouble() ?? 1.5,
            ),
          );
        }
      }
      if (newBlocks.isNotEmpty) {
        setState(() {
          _blocks
            ..clear()
            ..addAll(newBlocks);
          _advice = (res['advice'] ?? '').toString();
        });
        await _saveLocal();
        if (mounted) {
          showAppToast(context, 'تم تنظيم جدولك الأسبوعي ذكياً بنجاح!');
        }
      } else {
        showAppToast(
          context,
          'لم يتم استلام جدول كافٍ، جرّب وصفاً أوضح',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  void _addManualBlock() {
    final topic = _manualTopicCtrl.text.trim();
    if (topic.isEmpty) {
      showAppToast(
        context,
        'اكتب الموضوع أو الفصل المطلوب دراسته',
        isError: true,
      );
      return;
    }
    setState(() {
      _blocks.add(
        _ScheduleBlock(
          id: 'm_${DateTime.now().millisecondsSinceEpoch}',
          day: _manualDay,
          subject: _manualSubject,
          topic: topic,
          time: _manualTimeCtrl.text.trim().isEmpty
              ? '04:00 م'
              : _manualTimeCtrl.text.trim(),
          hours: _manualHours,
        ),
      );
      _selectedDay = _manualDay;
      _manualTopicCtrl.clear();
    });
    _saveLocal();
    showAppToast(context, 'تمت إضافة الحصة إلى جدول يوم $_manualDay ✓');
  }

  Map<String, double> get _hoursBySubject {
    final map = <String, double>{};
    for (final s in AppConstants.iraqi6thSubjects) {
      map[s] = 0;
    }
    for (final b in _blocks) {
      map[b.subject] = (map[b.subject] ?? 0) + b.hours;
    }
    return map;
  }

  Map<String, double> get _hoursByDay {
    final map = <String, double>{};
    for (final d in _days) {
      map[d] = 0;
    }
    for (final b in _blocks) {
      map[b.day] = (map[b.day] ?? 0) + b.hours;
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final totalHours = _blocks.fold<double>(0, (s, b) => s + b.hours);
    final doneCount = _blocks.where((b) => b.done).length;
    final dayBlocks = _blocks.where((b) => b.day == _selectedDay).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'نظّم جدولي',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: c.text,
                      ),
                    ),
                  ),
                  StatusTag(
                    '${totalHours.toStringAsFixed(1)} س · المنجز $doneCount/${_blocks.length}',
                    tone: TagTone.primary,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ModePill(
                      label: 'تنظيم تلقائي',
                      icon: Icons.auto_awesome_rounded,
                      active: _aiMode,
                      colors: c,
                      onTap: () => setState(() => _aiMode = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ModePill(
                      label: 'تنظيم يدوي',
                      icon: Icons.edit_calendar_rounded,
                      active: !_aiMode,
                      colors: c,
                      onTap: () => setState(() => _aiMode = false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_aiMode)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'اشرح حالتك الدراسية للذكاء الاصطناعي',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _situationCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'مثال: عندي تراكم بالفيزياء الفصل الأول والكيمياء الفصل الثاني، وأدرس 6 ساعات يومياً بعد المدرسة...',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children:
                        [
                          'متأخر بالفيزياء والكيمياء',
                          'مراجعة شاملة قبل الامتحان',
                          'تنظيم يومي متوازن مع المدرسة',
                        ].map((preset) {
                          return ActionChip(
                            label: Text(
                              preset,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onPressed: () {
                              _situationCtrl.text = preset;
                            },
                          );
                        }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        'ساعات الدراسة يومياً: ${_dailyHours.round()} ساعات',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _dailyHours,
                          min: 2,
                          max: 12,
                          divisions: 10,
                          label: '${_dailyHours.round()} س',
                          onChanged: (v) => setState(() => _dailyHours = v),
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: _generating ? null : _generateAiSchedule,
                    icon: _generating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.auto_awesome_rounded),
                    label: Text(
                      _generating
                          ? 'جارٍ بناء جدولك الذكي…'
                          : 'نظّم جدولي تلقائياً',
                    ),
                  ),
                  if (_advice.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '💡 $_advice',
                        style: TextStyle(fontSize: 12.5, color: c.text),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'إضافة حصة دراسية يدوياً',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _manualDay,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'اليوم',
                            isDense: true,
                          ),
                          items: _days
                              .map(
                                (d) =>
                                    DropdownMenuItem(value: d, child: Text(d)),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _manualDay = v ?? 'السبت'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _manualSubject,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'المادة',
                            isDense: true,
                          ),
                          items: AppConstants.iraqi6thSubjects
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                          onChanged: (v) => setState(
                            () => _manualSubject =
                                v ?? AppConstants.iraqi6thSubjects.first,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _manualTopicCtrl,
                    decoration: const InputDecoration(
                      labelText: 'الفصل / الموضوع',
                      hintText: 'مثال: الفصل الأول — المتسعات',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualTimeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'الوقت',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<double>(
                          initialValue: _manualHours,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'المدة',
                            isDense: true,
                          ),
                          items: const [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0]
                              .map(
                                (h) => DropdownMenuItem(
                                  value: h,
                                  child: Text('$h ساعة'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _manualHours = v ?? 1.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _addManualBlock,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('إضافة للجدول'),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),

        // ─── رسم بياني موحد وهادئ لتوزيع الساعات ───
        _BarChartCard(
          title: 'توزيع ساعات الدراسة',
          data: _chartByDay ? _hoursByDay : _hoursBySubject,
          colors: c,
          byDay: _chartByDay,
          onToggleMode: (byDay) => setState(() => _chartByDay = byDay),
          shortLabel: _chartByDay
              ? null
              : (k) => k.replaceAll('اللغة ', '').replaceAll('التربية ', ''),
        ),
        const SizedBox(height: 14),

        // ─── جدول اليوم والأسبوع ───
        Text(
          'الجدول اليومي',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: c.text,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _days.map((d) {
              final active = d == _selectedDay;
              final count = _blocks.where((b) => b.day == d).length;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: InkWell(
                  onTap: () => setState(() => _selectedDay = d),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: active ? c.primarySoft : c.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: active ? c.primary : c.border),
                    ),
                    child: Text(
                      '$d ($count)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active ? c.primary : c.text,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (dayBlocks.isEmpty)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: c.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'لا توجد حصص مجدولة ليوم $_selectedDay',
                  style: TextStyle(color: c.muted),
                ),
              ),
            ),
          )
        else
          ...dayBlocks.map(
            (b) => Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: c.border),
              ),
              child: ListTile(
                leading: Checkbox(
                  value: b.done,
                  onChanged: (v) {
                    setState(() => b.done = v == true);
                    _saveLocal();
                  },
                ),
                title: Text(
                  '${b.subject} — ${b.topic}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    decoration: b.done ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: Text(
                  '${b.time} · ${b.hours} ساعة',
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
                trailing: IconButton(
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: c.muted,
                  ),
                  onPressed: () {
                    setState(() => _blocks.removeWhere((x) => x.id == b.id));
                    _saveLocal();
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.icon,
    required this.active,
    required this.colors,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool active;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          color: active ? colors.primary : colors.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? colors.primary : colors.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: active ? Colors.white : colors.muted),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : colors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarChartCard extends StatelessWidget {
  const _BarChartCard({
    required this.title,
    required this.data,
    required this.colors,
    required this.byDay,
    required this.onToggleMode,
    this.shortLabel,
  });

  final String title;
  final Map<String, double> data;
  final AppThemeColors colors;
  final bool byDay;
  final void Function(bool byDay) onToggleMode;
  final String Function(String)? shortLabel;

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList();
    final maxVal = math.max(
      1.0,
      entries.fold<double>(0, (m, e) => e.value > m ? e.value : m),
    );
    final fill = colors.primary;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: colors.text,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: colors.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => onToggleMode(true),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: byDay
                                ? colors.primarySoft
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'الأيام',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: byDay ? colors.primary : colors.muted,
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => onToggleMode(false),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: !byDay
                                ? colors.primarySoft
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'المواد',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: !byDay ? colors.primary : colors.muted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 155,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: entries.map((e) {
                  final ratio = (e.value / maxVal).clamp(0.0, 1.0);
                  final label = shortLabel != null ? shortLabel!(e.key) : e.key;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            e.value == 0
                                ? '0'
                                : e.value.toStringAsFixed(
                                    e.value % 1 == 0 ? 0 : 1,
                                  ),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: colors.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 350),
                            height: math.max(6.0, ratio * 96.0),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [fill, fill.withValues(alpha: 0.65)],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleBlock {
  final String id;
  final String day;
  final String subject;
  final String topic;
  final String time;
  final double hours;
  bool done;

  _ScheduleBlock({
    required this.id,
    required this.day,
    required this.subject,
    required this.topic,
    required this.time,
    required this.hours,
    this.done = false,
  });

  factory _ScheduleBlock.fromJson(Map<String, dynamic> j) => _ScheduleBlock(
    id: (j['id'] ?? '').toString(),
    day: (j['day'] ?? 'السبت').toString(),
    subject: (j['subject'] ?? 'الفيزياء').toString(),
    topic: (j['topic'] ?? '').toString(),
    time: (j['time'] ?? '04:00 م').toString(),
    hours: (j['hours'] as num?)?.toDouble() ?? 1.5,
    done: j['done'] == true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'day': day,
    'subject': subject,
    'topic': topic,
    'time': time,
    'hours': hours,
    'done': done,
  };
}
