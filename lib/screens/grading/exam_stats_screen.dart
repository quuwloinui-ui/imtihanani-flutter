import '../../core/l10n/app_strings.dart';
import '../../repositories/grading_repository.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/stats_model.dart';
import '../../services/pdf_export_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_tag.dart';

class ExamStatsScreen extends StatefulWidget {
  final String examId;
  const ExamStatsScreen({super.key, required this.examId});

  @override
  State<ExamStatsScreen> createState() => _ExamStatsScreenState();
}

class _ExamStatsScreenState extends State<ExamStatsScreen> {
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  ExamStats? _stats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await GradingRepository.instance.stats(widget.examId);
      if (!mounted) return;
      setState(() {
        _stats = ExamStats.fromJson(res);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _exportPdf() async {
    final s = _stats;
    if (s == null || _exporting) return;
    setState(() => _exporting = true);
    showAppToast(context, 'جارٍ تجهيز ملف PDF…');
    try {
      final bytes = await PdfExportService.buildResultsPdf(s);
      final safeName =
          'نتائج-${s.title.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')}.pdf';
      await Printing.sharePdf(bytes: bytes, filename: safeName);
    } catch (e) {
      if (mounted) {
        showAppToast(context, 'تعذّر إنشاء الملف: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final s = _stats;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: SubPageHeader(title: s?.title ?? 'الإحصائيات'),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null || s == null
                ? Center(
                    child:
                        Text(_error ?? 'خطأ', style: TextStyle(color: c.error)))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('📈 الإحصائيات',
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: c.text)),
                              const SizedBox(height: 10),
                              GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                childAspectRatio: 2.1,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                children: [
                                  _tile('${s.total}', AppStrings.students),
                                  _tile('${s.submitted}', AppStrings.submitted),
                                  _tile('${s.none}',
                                      AppStrings.notSubmittedPlural),
                                  _tile('${s.graded}', AppStrings.gradedLabel),
                                ],
                              ),
                              if (s.pending > 0) ...[
                                const SizedBox(height: 8),
                                Text('بانتظار التصحيح: ${s.pending}',
                                    style: TextStyle(color: c.muted)),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (s.graded > 0) ...[
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('الدرجات',
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: c.text)),
                                const SizedBox(height: 10),
                                GridView.count(
                                  crossAxisCount: 2,
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  childAspectRatio: 2.1,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  children: [
                                    _tile(
                                      '${Formatters.formatNum(s.avg)} / ${Formatters.formatNum(s.max)}',
                                      AppStrings.average,
                                    ),
                                    _tile(
                                      '${s.max > 0 ? (s.avg / s.max * 100).round() : 0}%',
                                      'نسبة المتوسط',
                                    ),
                                    _tile(Formatters.formatNum(s.hi), 'الأعلى'),
                                    _tile(Formatters.formatNum(s.lo), 'الأدنى'),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text('توزيع الطلاب',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: c.text)),
                                const SizedBox(height: 8),
                                ..._buildDist(s, c),
                              ],
                            ),
                          ),
                        ),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('متوسط كل سؤال',
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: c.text)),
                                const SizedBox(height: 8),
                                ..._buildQs(s, c),
                              ],
                            ),
                          ),
                        ),
                        if (s.groups.length > 1)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('المتوسط حسب المجموعة',
                                      style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: c.text)),
                                  const SizedBox(height: 8),
                                  ...s.groups.map((g) => Column(
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text('${g.name} (${g.n})'),
                                              Text(
                                                '${Formatters.formatNum(g.avg)} / ${Formatters.formatNum(s.max)}',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.w700),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          _Bar(
                                              value: g.avg,
                                              max: s.max,
                                              color: c.primary),
                                          const SizedBox(height: 8),
                                        ],
                                      )),
                                ],
                              ),
                            ),
                          ),
                      ] else
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Center(
                              child: Text('لا توجد أوراق مصححة بعد',
                                  style: TextStyle(color: c.muted)),
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _exporting ? null : _exportPdf,
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('⬇️ تصدير النتائج PDF'),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 48)),
                      ),
                    ],
                  ),
      ),
    );
  }

  List<Widget> _buildDist(ExamStats s, dynamic c) {
    const labels = ['أقل من 50%', '50% – 64%', '65% – 79%', '80% فأكثر'];
    final dm = math.max(1, s.dist.fold(0, math.max));
    return [
      for (int i = 0; i < 4 && i < s.dist.length; i++) ...[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(labels[i], style: TextStyle(color: c.muted)),
            Text('${s.dist[i]}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 4),
        _Bar(value: s.dist[i].toDouble(), max: dm.toDouble(), color: c.primary),
        const SizedBox(height: 8),
      ],
    ];
  }

  List<Widget> _buildQs(ExamStats s, dynamic c) {
    int hardest = -1;
    if (s.qs.length > 1) {
      for (int i = 0; i < s.qs.length; i++) {
        final q = s.qs[i];
        if (q.max > 0 &&
            (hardest < 0 ||
                q.avg / q.max < s.qs[hardest].avg / s.qs[hardest].max)) {
          hardest = i;
        }
      }
    }
    return [
      for (int i = 0; i < s.qs.length; i++) ...[
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Text(s.qs[i].n),
                  if (i == hardest) ...[
                    const SizedBox(width: 6),
                    const StatusTag('الأصعب', tone: TagTone.red),
                  ],
                ],
              ),
            ),
            Text(
              '${Formatters.formatNum(s.qs[i].avg)} / ${Formatters.formatNum(s.qs[i].max)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _Bar(
          value: s.qs[i].avg,
          max: s.qs[i].max,
          color: i == hardest ? c.no : c.primary,
        ),
        const SizedBox(height: 8),
      ],
    ];
  }

  Widget _tile(String val, String label) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(val,
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700, color: c.text)),
          Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double value;
  final double max;
  final Color color;

  const _Bar({required this.value, required this.max, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final ratio = max > 0 ? (value / max).clamp(0.0, 1.0) : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: ratio,
        minHeight: 8,
        backgroundColor: c.primarySoft,
        color: color,
      ),
    );
  }
}
