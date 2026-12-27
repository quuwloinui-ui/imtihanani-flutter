import 'dart:async' show unawaited;
import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../repositories/exam_repository.dart';
import '../../repositories/group_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/exam_model.dart';
import '../../models/group_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_tag.dart';
import '../grading/exam_stats_screen.dart';
import 'exam_images_screen.dart';

class AdminExamsScreen extends StatefulWidget {
  const AdminExamsScreen({super.key});

  @override
  State<AdminExamsScreen> createState() => _AdminExamsScreenState();
}

class _AdminExamsScreenState extends State<AdminExamsScreen> {
  bool _loading = true;
  List<ExamModel> _exams = [];
  List<GroupModel> _groups = [];

  final _titleCtrl = TextEditingController();
  final _minsCtrl = TextEditingController(text: '60');
  final _qsCtrl = TextEditingController(text: '10,10,10');
  DateTime _startDt = DateTime.now();
  bool _allGroups = true;
  final Set<String> _selectedGroups = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _minsCtrl.dispose();
    _qsCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        ExamRepository.instance.examsRaw(),
        GroupRepository.instance.groups(),
      ]);
      if (!mounted) return;
      if (res[0]['now'] is num) {
        context
            .read<AuthProvider>()
            .updateServerTime((res[0]['now'] as num).toInt());
      }
      final exams = ((res[0]['exams'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.start.compareTo(a.start));
      final groups = ((res[1]['groups'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => GroupModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final role = context.read<AuthProvider>().user?.role ?? '';
      if (AppConstants.isTeacherScope(role) &&
          groups.length == 1 &&
          _selectedGroups.isEmpty) {
        _selectedGroups.add(groups.first.id);
      }
      setState(() {
        _exams = exams;
        _groups = groups;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAppToast(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _startDt,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startDt),
    );
    if (time == null || !mounted) return;
    setState(() {
      _startDt =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _createExam() async {
    final title = _titleCtrl.text.trim();
    final qs = <Map<String, dynamic>>[];
    final parts = _qsCtrl.text.split(',');
    for (int i = 0; i < parts.length; i++) {
      final v = double.tryParse(parts[i].trim()) ?? 0;
      if (v > 0) qs.add({'n': 'س${i + 1}', 'max': v});
    }
    if (title.isEmpty || qs.isEmpty) {
      showAppToast(context, 'اكتب العنوان ودرجات الأسئلة', isError: true);
      return;
    }
    final role = context.read<AuthProvider>().user?.role ?? '';
    final isAdm = AppConstants.isAdmin(role);
    final gids = (isAdm && _allGroups) ? <String>[] : _selectedGroups.toList();
    if (gids.isEmpty && !(isAdm && _allGroups)) {
      showAppToast(context, 'اختر مجموعة واحدة على الأقل', isError: true);
      return;
    }

    try {
      final res = await ExamRepository.instance.save({
        'title': title,
        'start': _startDt.millisecondsSinceEpoch,
        'mins': int.tryParse(_minsCtrl.text.trim()) ?? 60,
        'qs': qs,
        'gids': gids,
      });
      if (!mounted) return;
      _titleCtrl.clear();
      final created =
          ExamModel.fromJson(Map<String, dynamic>.from(res['exam']));
      showAppToast(context, 'تم إنشاء الامتحان، ارفع الأسئلة الآن');
      await AppNav.push(context, ExamImagesScreen(exam: created));
      unawaited(_load());
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _endExam(ExamModel e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إنهاء الامتحان'),
        content: const Text('إنهاء الامتحان الآن؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إنهاء')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ExamRepository.instance.end(e.id);
      unawaited(_load());
    } catch (ex) {
      if (mounted) showAppToast(context, ex.toString(), isError: true);
    }
  }

  Future<void> _delExam(ExamModel e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الامتحان'),
        content: const Text('حذف الامتحان؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(AppStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ExamRepository.instance.remove(e.id);
      unawaited(_load());
    } catch (ex) {
      if (mounted) showAppToast(context, ex.toString(), isError: true);
    }
  }

  String _groupName(String gid) => _groups
      .firstWhere((g) => g.id == gid,
          orElse: () => const GroupModel(id: '', name: 'مجموعة'))
      .name;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final auth = context.watch<AuthProvider>();
    final user = auth.user!;
    final isAdm = AppConstants.isAdmin(user.role);
    final isFull = AppConstants.isFullAdmin(user.role);
    final isTch = AppConstants.isTeacherScope(user.role);
    final mineG = _groups.map((g) => g.id).toSet();
    final nowMs = auth.nowMs();

    bool canEditExam(ExamModel e) =>
        isAdm || (e.gids.isNotEmpty && e.gids.every((g) => mineG.contains(g)));

    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            child: ExpansionTile(
              title: const Text('امتحان جديد',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(labelText: 'العنوان')),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('وقت البدء'),
                  subtitle: Text(Formatters.formatDateTime(
                      _startDt.millisecondsSinceEpoch)),
                  trailing: OutlinedButton(
                      onPressed: _pickDateTime, child: const Text('تغيير')),
                ),
                TextField(
                  controller: _minsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'المدة (دقيقة)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _qsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'درجات الأسئلة (افصل بفاصلة، مثال: 10,10,20)',
                  ),
                ),
                const SizedBox(height: 10),
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('لمن هذا الامتحان؟',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                if (isAdm)
                  CheckboxListTile(
                    value: _allGroups,
                    title: const Text('امتحان موحّد لكل المجموعات'),
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (v) => setState(() => _allGroups = v ?? true),
                  ),
                if (!isAdm || !_allGroups)
                  ..._groups.map((g) => CheckboxListTile(
                        value: _selectedGroups.contains(g.id),
                        title: Text(g.name),
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (v) => setState(() {
                          if (v == true) {
                            _selectedGroups.add(g.id);
                          } else {
                            _selectedGroups.remove(g.id);
                          }
                        }),
                      )),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: _createExam,
                  child: const Text('إنشاء ثم رفع الأسئلة'),
                ),
              ],
            ),
          ),
          if (_exams.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                    child: Text('لا توجد امتحانات',
                        style: TextStyle(color: c.muted))),
              ),
            )
          else
            ..._exams.map((e) {
              final st = e.statusAt(nowMs);
              final editable = canEditExam(e);
              final canDel = isFull || (isTch && editable && e.by == user.code);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(e.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 15)),
                          ),
                          examStatusTag(st),
                        ],
                      ),
                      const SizedBox(height: 6),
                      e.gids.isNotEmpty
                          ? StatusTag(
                              e.gids.map(_groupName).join('، '),
                              tone: TagTone.orange,
                            )
                          : const StatusTag('موحّد لكل المجموعات'),
                      const SizedBox(height: 6),
                      Text(
                        '${Formatters.formatDateTime(e.start)} · ${e.mins} دقيقة · ${Formatters.formatNum(e.maxScore)} درجة · أسئلة: ${e.qimgs.length} · نموذجية: ${e.aimgs.length}',
                        style: TextStyle(color: c.muted, fontSize: 12.5),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (editable)
                            ElevatedButton(
                              onPressed: () async {
                                await AppNav.push(
                                    context, ExamImagesScreen(exam: e));
                                unawaited(_load());
                              },
                              child: const Text('📎 الأسئلة والإجابات'),
                            ),
                          OutlinedButton(
                            onPressed: () => AppNav.push(
                                context, ExamStatsScreen(examId: e.id)),
                            child: const Text('📈 إحصائيات'),
                          ),
                          if (st != ExamStatus.end && editable)
                            OutlinedButton(
                              onPressed: () => _endExam(e),
                              child: const Text('إنهاء الآن'),
                            ),
                          if (canDel)
                            OutlinedButton(
                              onPressed: () => _delExam(e),
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: c.error),
                              child: const Text(AppStrings.delete),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
