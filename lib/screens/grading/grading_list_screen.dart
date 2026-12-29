import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../repositories/exam_repository.dart';
import '../../repositories/grading_repository.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/exam_model.dart';
import '../../models/stats_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_tag.dart';
import 'exam_stats_screen.dart';
import 'grading_paper_screen.dart';
import 'grading_paper_controller.dart';
import '../../core/utils/app_log.dart';

class GradingListScreen extends StatefulWidget {
  final ExamModel exam;
  const GradingListScreen({super.key, required this.exam});

  @override
  State<GradingListScreen> createState() => _GradingListScreenState();
}

class _GradingListScreenState extends State<GradingListScreen> {
  late ExamModel _exam;
  List<StudentSubRow> _rows = [];
  String _gv = '';
  String _filter = 'all'; // all, sent, done, none, obj
  String _search = '';
  bool _loading = true;
  RankResult? _rank;
  bool _showRank = false;

  Timer? _pollTimer;
  String? _last;
  bool _reading = false;
  int _limit = 50;
  Future<void> _openPaper(StudentSubRow row) async {
    if (_reading) return;
    _reading = true;
    _pollTimer?.cancel();
    try {
      await AppNav.push(
        context,
        GradingPaperScreen(
          exam: _exam,
          studentCode: row.code,
          studentName: row.name,
          allRows: _rows,
        ),
      );
    } finally {
      _reading = false;
      if (mounted) unawaited(_load());
    }
  }

  int _idle = 0;

  @override
  void initState() {
    super.initState();
    _exam = widget.exam;
    _load();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final user = context.read<AuthProvider>().user;
      final res = await GradingRepository.instance.submissions(_exam.id);
      if (user?.role == 'grader' && mounted) {
        _last = await GradingPaperController.lastPaper(user!.code, _exam.id);
      }
      if (!mounted) return;
      _gv = (res['v'] ?? '').toString();
      final list = ((res['rows'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => StudentSubRow.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      setState(() {
        _rows = list;
        _loading = false;
      });
      _schedulePoll();
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAppToast(context, e.toString(), isError: true);
      }
    }
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    if (_reading || !mounted) return;
    const delays = [30, 45, 60, 120];
    final sec = delays[_idle.clamp(0, delays.length - 1)];
    _pollTimer = Timer(Duration(seconds: sec), _pollOnce);
  }

  Future<void> _pollOnce() async {
    if (!mounted) return;
    try {
      final res = await GradingRepository.instance.submissionsIfChanged(
        _exam.id,
        _gv,
      );
      if (!mounted) return;
      if (res['same'] == true) {
        _idle++;
      } else {
        _idle = 0;
        _gv = (res['v'] ?? '').toString();
        setState(() {
          _rows = ((res['rows'] as List?) ?? [])
              .whereType<Map>()
              .map((e) => StudentSubRow.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      }
    } catch (e, st) {
      AppLog.error('grading_list_screen', e, st);
      _idle++;
    }
    _schedulePoll();
  }

  Future<void> _toggleRank() async {
    if (_showRank) {
      setState(() => _showRank = false);
      return;
    }
    try {
      final res = await GradingRepository.instance.ranking(_exam.id);
      if (!mounted) return;
      setState(() {
        _rank = RankResult.fromJson(res);
        _showRank = true;
      });
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _togglePublishRank() async {
    try {
      final next = !_exam.pub;
      await ExamRepository.instance.setPublished(_exam.id, next);
      if (!mounted) return;
      setState(() => _exam = _exam.copyWith(pub: next));
      showAppToast(
        context,
        next ? 'تم نشر الترتيب للطلاب' : 'تم إخفاء الترتيب',
      );
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? '';
    final canPub = AppConstants.isManager(role) || role == 'assistant';

    final filtered = _rows.where((r) {
      final matchesFilter = switch (_filter) {
        'sent' => r.n > 0 && !r.graded,
        'none' => r.n == 0,
        'done' => r.graded,
        'obj' => r.obj,
        _ => true,
      };
      if (!matchesFilter) return false;
      if (_search.isEmpty) return true;
      return r.name.contains(_search) ||
          r.code.toUpperCase().contains(_search.toUpperCase());
    }).toList();

    final last = _rows.where((r) => r.code == _last && r.n > 0).firstOrNull;
    final sentCount = _rows.where((r) => r.n > 0 && !r.graded).length;
    final doneCount = _rows.where((r) => r.graded).length;
    final noneCount = _rows.where((r) => r.n == 0).length;
    final objCount = _rows.where((r) => r.obj).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: SubPageHeader(title: _exam.title),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (sentCount + doneCount > 0) ...[
                              Text(
                                'تم تصحيح $doneCount من ${sentCount + doneCount} ورقة مرفوعة',
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: doneCount / (sentCount + doneCount),
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (last != null)
                              TextButton.icon(
                                onPressed: () => _openPaper(last),
                                icon: const Icon(Icons.history),
                                label: Text('آخر ورقة • ${last.name}'),
                              ),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _filterBtn('الكل ${_rows.length}', 'all'),
                                _filterBtn(
                                  'بانتظار التصحيح $sentCount',
                                  'sent',
                                ),
                                _filterBtn('مُصحّح $doneCount', 'done'),
                                _filterBtn('لم يسلّم $noneCount', 'none'),
                                if (objCount > 0)
                                  _filterBtn(
                                    '📩 طلبات مراجعة $objCount',
                                    'obj',
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              decoration: const InputDecoration(
                                hintText: 'بحث بالاسم أو الكود',
                              ),
                              onChanged: (v) =>
                                  setState(() => _search = v.trim()),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: _toggleRank,
                                  child: const Text('🏆 عرض الترتيب'),
                                ),
                                OutlinedButton(
                                  onPressed: () => AppNav.push(
                                    context,
                                    ExamStatsScreen(examId: _exam.id),
                                  ),
                                  child: const Text('📈 الإحصائيات'),
                                ),
                                if (canPub)
                                  _exam.pub
                                      ? OutlinedButton(
                                          onPressed: _togglePublishRank,
                                          child: const Text(
                                            'إخفاء الترتيب عن الطلاب',
                                          ),
                                        )
                                      : ElevatedButton(
                                          onPressed: _togglePublishRank,
                                          child: const Text(
                                            'نشر الترتيب للطلاب',
                                          ),
                                        ),
                              ],
                            ),
                            if (_showRank && _rank != null) ...[
                              const Divider(height: 20),
                              if (_rank!.rows.isEmpty)
                                Text(
                                  'لا توجد نتائج مصححة بعد',
                                  style: TextStyle(color: c.muted),
                                )
                              else
                                ..._rank!.rows.map(
                                  (x) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 3,
                                    ),
                                    child: Row(
                                      children: [
                                        StatusTag(
                                          '${x.rank}',
                                          tone: x.rank <= 3
                                              ? TagTone.orange
                                              : TagTone.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(child: Text(x.name)),
                                        Text(
                                          '${Formatters.formatNum(x.total)} / ${Formatters.formatNum(_rank!.max)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'لا يوجد',
                              style: TextStyle(color: c.muted),
                            ),
                          ),
                        ),
                      )
                    else
                      ...filtered
                          .take(_limit)
                          .map(
                            (r) => Card(
                              child: ListTile(
                                onTap: () => _openPaper(r),
                                title: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: c.primarySoft,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          r.code.toUpperCase(),
                                          style: TextStyle(
                                            color: c.primary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      r.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      '${r.n} صفحة',
                                      style: TextStyle(
                                        color: c.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (r.done && !r.graded)
                                      const StatusTag("مُسلّمة"),
                                    if (r.obj)
                                      const StatusTag(
                                        'طلب مراجعة',
                                        tone: TagTone.red,
                                      ),
                                  ],
                                ),
                                trailing: r.graded
                                    ? StatusTag(
                                        '${Formatters.formatNum(r.total)}/${Formatters.formatNum(_exam.maxScore)}',
                                        tone: TagTone.green,
                                      )
                                    : (r.n > 0
                                          ? const StatusTag(
                                              'بانتظار',
                                              tone: TagTone.orange,
                                            )
                                          : const StatusTag(
                                              AppStrings.notSubmitted,
                                              tone: TagTone.neutral,
                                            )),
                              ),
                            ),
                          ),
                    if (filtered.length > _limit)
                      OutlinedButton(
                        onPressed: () => setState(() => _limit += 50),
                        child: Text(
                          'عرض المزيد • $_limit من ${filtered.length}',
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _filterBtn(String label, String key) {
    final active = _filter == key;
    return active
        ? ElevatedButton(
            onPressed: () => setState(() => _filter = key),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(label, style: const TextStyle(fontSize: 13)),
          )
        : OutlinedButton(
            onPressed: () => setState(() => _filter = key),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(label, style: const TextStyle(fontSize: 13)),
          );
  }
}
