import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/app_log.dart';
import '../../models/dream_radar_model.dart';
import '../../providers/dream_radar_provider.dart';
import '../../widgets/status_tag.dart';
import '../ai/ai_assistant_screen.dart';
import '../qa/booklet_qa_screen.dart';

class DreamRadarScreen extends StatefulWidget {
  const DreamRadarScreen({super.key});

  @override
  State<DreamRadarScreen> createState() => _DreamRadarScreenState();
}

class _DreamRadarScreenState extends State<DreamRadarScreen> {
  final GlobalKey _shareCardKey = GlobalKey();
  bool _sharing = false;

  Future<void> _openCollegePicker(DreamRadarProvider radar) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CollegePickerSheet(radar: radar),
    );
  }

  Future<void> _openShareSheet(DreamRadarProvider radar) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.watch<ThemeProvider>().colors(ctx);
        return Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: c.border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.line,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'شارك بطاقة حلمك (بدون اسم أو بيانات خاصة)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 14),
                RepaintBoundary(
                  key: _shareCardKey,
                  child: _ShareableDreamCard(radar: radar, colors: c),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _sharing ? null : () => _captureAndShare(ctx),
                  icon: const Icon(Icons.share_rounded),
                  label: Text(_sharing ? 'جاري التجهيز...' : 'مشاركة الصورة'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _captureAndShare(BuildContext sheetContext) async {
    setState(() => _sharing = true);
    try {
      final boundary = _shareCardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('تعذّر التقاط البطاقة');
      }
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('تعذّر تحويل الصورة');
      }
      final bytes = byteData.buffer.asUint8List();
      final xFile = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'dream_radar_2027.png',
      );
      if (sheetContext.mounted) Navigator.of(sheetContext).pop();
      await Share.shareXFiles(
        [xFile],
        text: 'تقدّمي في رادار حلمك — منصة امتحاناني 🎓✨',
      );
    } catch (e, st) {
      AppLog.error('dream_radar_share', e, st);
      if (mounted) {
        showAppToast(context, 'تعذّر مشاركة البطاقة حالياً', isError: true);
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _openBookletQa() {
    AppNav.push(
      context,
      Scaffold(
        appBar: AppBar(title: const Text('الملازم س&ج')),
        body: const BookletQaScreen(),
      ),
    );
  }

  void _openAiAssistant() {
    AppNav.push(
      context,
      Scaffold(
        appBar: AppBar(title: const Text('المساعد الذكي')),
        body: const AiAssistantScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final radar = context.watch<DreamRadarProvider>();
    final predicted = radar.predictedAverage;
    final target = radar.targetAverage;
    final gap = radar.gapToTarget;
    final qualified = radar.isQualified;
    final entries = radar.subjectEntries;
    final diagnostics = radar.lostMarksDiagnostics;
    final tasks = radar.weeklyTasks;
    final doneTasks = tasks.where((t) => t.done).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('رادار حلمك'),
        actions: [
          IconButton(
            tooltip: 'شارك بطاقة حلمك',
            onPressed: () => _openShareSheet(radar),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          // 1. بطاقة الهدف والمعدل المتوقع (الزمرد والذهب)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: c.heroGradient,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: c.gold.withValues(alpha: 0.5)),
              boxShadow: [
                BoxShadow(
                  color: c.primary.withValues(alpha: 0.24),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        qualified
                            ? '✦ مؤهل للقبول المركزي'
                            : '✦ متبقي ${gap.toStringAsFixed(1)}% عن الهدف',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _openCollegePicker(radar),
                      icon: const Icon(Icons.tune_rounded,
                          size: 16, color: Colors.white),
                      label: const Text(
                        'تغيير الهدف',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _DreamGauge(
                      predicted: predicted,
                      target: target,
                      gold: c.gold,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            radar.customTarget != null
                                ? 'هدفك المخصص'
                                : radar.selectedCollege.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            radar.customTarget != null
                                ? 'معدل القبول المطلوب: ${target.toStringAsFixed(1)}%'
                                : '${radar.selectedCollege.university} · ${target.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            qualified
                                ? 'أداؤك الحالي يتجاوز معدل القبول بـ ${(predicted - target).toStringAsFixed(1)}%'
                                : 'رفع ${diagnostics.isNotEmpty ? diagnostics.first.subject : "أضعف مادة"} يقربك فوراً من حلمك',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openShareSheet(radar),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('شارك بطاقة حلمك'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.28)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 2. رادار الدرجات المفقودة
          _SectionTitle(
            title: 'رادار الدرجات المفقودة',
            subtitle: 'أكثر المواضيع التي تسحب معدلك حالياً',
            icon: Icons.track_changes_rounded,
            color: c.no,
          ),
          const SizedBox(height: 8),
          ...diagnostics.map((d) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            d.subject,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.text,
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusTag(
                            '${d.currentScore.toStringAsFixed(0)}%',
                            tone: d.currentScore >= target
                                ? TagTone.green
                                : TagTone.orange,
                          ),
                          const Spacer(),
                          if (d.averageImpact > 0.1)
                            StatusTag(
                              'يكلفك −${d.averageImpact.toStringAsFixed(1)}% من المعدل',
                              tone: TagTone.red,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'التركيز الوزاري: ${d.keyChapter}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        d.tip,
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _openBookletQa,
                              icon: const Icon(Icons.menu_book_rounded, size: 17),
                              label: const Text('راجع في الملازم',
                                  style: TextStyle(fontSize: 12.5)),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _openAiAssistant,
                              icon: const Icon(Icons.auto_awesome_rounded,
                                  size: 17),
                              label: const Text('اسأل المساعد',
                                  style: TextStyle(fontSize: 12.5)),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )),

          const SizedBox(height: 18),

          // 3. محاكي "ماذا لو؟" التفاعلي للمواد السبعة
          Row(
            children: [
              Expanded(
                child: _SectionTitle(
                  title: 'محاكي «ماذا لو؟» للمواد',
                  subtitle: 'حرّك الدرجات لترى أثرها على معدلك',
                  icon: Icons.tune_rounded,
                  color: c.primary,
                ),
              ),
              if (radar.hasManualOverrides)
                TextButton(
                  onPressed: radar.resetOverridesToRealExams,
                  child: const Text('إعادة ضبط'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Column(
                children: entries.map((entry) {
                  final sourceLabel = switch (entry.source) {
                    SubjectScoreSource.exam =>
                      'من امتحاناتك (${entry.examCount})',
                    SubjectScoreSource.manual => 'محاكاة يدوية',
                    SubjectScoreSource.baseline => 'تقدير مبدئي',
                  };
                  final sourceTone = switch (entry.source) {
                    SubjectScoreSource.exam => TagTone.green,
                    SubjectScoreSource.manual => TagTone.orange,
                    SubjectScoreSource.baseline => TagTone.neutral,
                  };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.subject,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: c.text,
                                ),
                              ),
                            ),
                            StatusTag(sourceLabel, tone: sourceTone),
                            const SizedBox(width: 8),
                            Text(
                              '${entry.score.round()}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: c.primary,
                              ),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7),
                          ),
                          child: Slider(
                            value: entry.score.clamp(0.0, 100.0),
                            min: 50,
                            max: 100,
                            divisions: 50,
                            activeColor: entry.score >= target
                                ? c.ok
                                : c.gold,
                            inactiveColor: c.border,
                            onChanged: (v) =>
                                radar.setSubjectScore(entry.subject, v),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 4. تحدي سد الفجوة الأسبوعي
          _SectionTitle(
            title: 'تحدي «سد الفجوة» الأسبوعي',
            subtitle: 'أُنجز $doneTasks من ${tasks.length} مهام',
            icon: Icons.bolt_rounded,
            color: c.gold,
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: tasks.map((task) {
                  return CheckboxListTile(
                    value: task.done,
                    onChanged: (_) => radar.toggleTask(task.id),
                    activeColor: c.ok,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: task.done ? c.muted : c.text,
                        decoration:
                            task.done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: Text(
                      '${task.subject} · ${task.gainHint}',
                      style: TextStyle(fontSize: 12, color: c.gold),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: c.text,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DreamGauge extends StatelessWidget {
  final double predicted;
  final double target;
  final Color gold;

  const _DreamGauge({
    required this.predicted,
    required this.target,
    required this.gold,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = target > 0 ? (predicted / target).clamp(0.0, 1.0) : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: ratio),
      duration: const Duration(milliseconds: 850),
      curve: Curves.easeOutCubic,
      builder: (context, anim, _) {
        return SizedBox(
          width: 94,
          height: 94,
          child: CustomPaint(
            painter: _GaugePainter(progress: anim, gold: gold),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${predicted.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'المتوقع',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double progress;
  final Color gold;

  _GaugePainter({required this.progress, required this.gold});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    final track = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    final arc = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.gold != gold;
}

class _CollegePickerSheet extends StatefulWidget {
  final DreamRadarProvider radar;
  const _CollegePickerSheet({required this.radar});

  @override
  State<_CollegePickerSheet> createState() => _CollegePickerSheetState();
}

class _CollegePickerSheetState extends State<_CollegePickerSheet> {
  String _cat = 'الكل';
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();
  late double _customVal;

  @override
  void initState() {
    super.initState();
    _customVal = widget.radar.targetAverage;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final categories = [
      'الكل',
      'المجموعة الطبية',
      'الهندسة',
      'التقنية والعلوم',
      'القانون والإدارية',
      'التربية والإنسانية',
    ];
    final q = _query.trim().toLowerCase();
    final items = kIraqiDreamColleges.where((x) {
      if (_cat != 'الكل' && x.category != _cat) return false;
      if (q.isEmpty) return true;
      return x.name.toLowerCase().contains(q) ||
          x.university.toLowerCase().contains(q) ||
          x.category.toLowerCase().contains(q);
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: c.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: c.line,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'اختر كليتك المستهدفة (${kIraqiDreamColleges.length} كلية وتخصص)',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: c.text,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث عن الكلية، الجامعة، أو المحافظة...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((cat) {
                final active = cat == _cat;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: active,
                    onSelected: (_) => setState(() => _cat = cat),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, idx) {
                final item = items[idx];
                final selected = widget.radar.customTarget == null &&
                    widget.radar.selectedCollege.id == item.id;
                return Card(
                  color: selected ? c.primarySoft : c.bg,
                  child: ListTile(
                    leading: Icon(item.icon,
                        color: selected ? c.primary : c.gold),
                    title: Text(
                      item.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                    subtitle: Text(
                      item.university,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                    trailing: StatusTag(
                      '${item.cutoff.toStringAsFixed(1)}%',
                      tone: selected ? TagTone.green : TagTone.orange,
                    ),
                    onTap: () {
                      widget.radar.selectCollege(item.id);
                      Navigator.of(context).pop();
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.bg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'أو حدد معدلاً مخصصاً:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: c.text,
                      ),
                    ),
                    Text(
                      '${_customVal.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: c.primary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _customVal.clamp(60.0, 100.0),
                  min: 60,
                  max: 100,
                  divisions: 80,
                  onChanged: (v) => setState(() => _customVal = v),
                ),
                ElevatedButton(
                  onPressed: () {
                    widget.radar.setCustomTarget(_customVal);
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 42),
                  ),
                  child: const Text('اعتماد المعدل المخصص'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareableDreamCard extends StatelessWidget {
  final DreamRadarProvider radar;
  final AppThemeColors colors;

  const _ShareableDreamCard({required this.radar, required this.colors});

  @override
  Widget build(BuildContext context) {
    final predicted = radar.predictedAverage;
    final target = radar.targetAverage;
    final readiness = radar.readinessPercent;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: colors.heroGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.gold, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.radar_rounded, color: colors.gold, size: 22),
              const SizedBox(width: 8),
              const Text(
                'رادار حلمك · دفعة 2027',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.gold.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: colors.gold),
                ),
                child: Text(
                  'الجاهزية ${readiness.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            radar.customTarget != null
                ? 'هدفي: معدل ${target.toStringAsFixed(1)}%'
                : 'هدفي: ${radar.selectedCollege.name}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (radar.customTarget == null)
            Text(
              '${radar.selectedCollege.university} (${target.toStringAsFixed(1)}%)',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 13,
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'المعدل المتوقع حالياً: ',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 13,
                ),
              ),
              Text(
                '${predicted.toStringAsFixed(1)}%',
                style: TextStyle(
                  color: colors.gold,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: target > 0 ? (predicted / target).clamp(0.0, 1.0) : 0.0,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(colors.gold),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'منصة امتحاناني · خطوة بخطوة نحو القبول المركزي 🎓',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
