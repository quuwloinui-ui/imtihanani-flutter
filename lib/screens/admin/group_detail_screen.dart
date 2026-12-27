import '../../core/l10n/app_strings.dart';
import '../../repositories/group_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/group_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_tag.dart';
import '../../core/utils/app_log.dart';

class GroupDetailScreen extends StatefulWidget {
  final GroupModel? group;
  final List<MetaItem> classes;
  final List<MetaItem> subjects;
  final List<UserModel> teachers;
  final List<UserModel> graders;
  final List<UserModel> assts;

  const GroupDetailScreen({
    super.key,
    this.group,
    required this.classes,
    required this.subjects,
    required this.teachers,
    required this.graders,
    required this.assts,
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  late TextEditingController _nameCtrl;
  late String _classId;
  late String _subjectId;
  late Set<String> _teachers;
  late Set<String> _graders;
  late Set<String> _assts;
  final Map<String, ({bool canGrade, bool canMonitor})> _perms = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final g = widget.group;
    _nameCtrl = TextEditingController(text: g?.name ?? '');
    _classId = g?.classId ?? '';
    _subjectId = g?.subjectId ?? '';
    _teachers = Set<String>.from(g?.teachers ?? []);
    _graders = Set<String>.from(g?.graders ?? []);
    _assts = Set<String>.from(g?.assts ?? []);
    if (g != null && g.id.isNotEmpty) {
      _loadAssignments(g.id);
    }
  }

  Future<void> _loadAssignments(String gid) async {
    try {
      final res = await GroupRepository.instance.assignments(gid);
      if (!mounted) return;
      final list = ((res['assignments'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => AssignmentPerm.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      setState(() {
        for (final a in list) {
          _perms['${a.role}:${a.user}'] =
              (canGrade: a.canGrade, canMonitor: a.canMonitor);
        }
      });
    } catch (e, st) {
      AppLog.error('group_detail_screen', e, st);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final role = context.read<AuthProvider>().user?.role ?? '';
    final isAdm = AppConstants.isAdmin(role);
    try {
      await GroupRepository.instance.saveGroup({
        'id': widget.group?.id ?? '',
        'name': _nameCtrl.text.trim(),
        if (isAdm) 'classId': _classId,
        if (isAdm) 'subjectId': _subjectId,
        if (isAdm) 'teachers': _teachers.toList(),
        'graders': _graders.toList(),
        'assts': _assts.toList(),
      });
      if (!mounted) return;
      showAppToast(context, AppStrings.saved);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePerm(String role, String userCode) async {
    final p = _perms['$role:$userCode'] ?? (canGrade: true, canMonitor: true);
    try {
      await GroupRepository.instance.saveAssignment({
        'group': widget.group!.id,
        'user': userCode,
        'role': role,
        'canGrade': p.canGrade,
        'canMonitor': p.canMonitor,
      });
      if (mounted) showAppToast(context, 'تم حفظ صلاحيات التكليف');
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _deleteGroup() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المجموعة'),
        content: const Text('حذف المجموعة؟ سيُفصل طلابها عنها.'),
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
      await GroupRepository.instance.deleteGroup({'id': widget.group!.id});
      if (!mounted) return;
      showAppToast(context, AppStrings.deleted);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? '';
    final isAdm = AppConstants.isAdmin(role);
    final isFull = AppConstants.isFullAdmin(role);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: SubPageHeader(
            title: widget.group?.name.isNotEmpty == true
                ? widget.group!.name
                : 'مجموعة جديدة'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                        controller: _nameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'اسم المجموعة')),
                    if (isAdm) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _classId,
                        decoration:
                            const InputDecoration(labelText: 'الصف الدراسي'),
                        items: [
                          const DropdownMenuItem(
                              value: '', child: Text('بدون ربط')),
                          ...widget.classes.map((x) => DropdownMenuItem(
                              value: x.id, child: Text(x.name))),
                        ],
                        onChanged: (v) => setState(() => _classId = v ?? ''),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _subjectId,
                        decoration: const InputDecoration(labelText: 'المادة'),
                        items: [
                          const DropdownMenuItem(
                              value: '', child: Text('بدون ربط')),
                          ...widget.subjects.map((x) => DropdownMenuItem(
                              value: x.id, child: Text(x.name))),
                        ],
                        onChanged: (v) => setState(() => _subjectId = v ?? ''),
                      ),
                      const SizedBox(height: 12),
                      const Text(AppStrings.roleGroupTeacher,
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      ...widget.teachers.map((u) => CheckboxListTile(
                            value: _teachers.contains(u.code),
                            title: Text(u.name),
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (v) => setState(() {
                              if (v == true) {
                                _teachers.add(u.code);
                              } else {
                                _teachers.remove(u.code);
                              }
                            }),
                          )),
                    ],
                    const SizedBox(height: 10),
                    const Text('المصححون',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    ...widget.graders.map((u) => CheckboxListTile(
                          value: _graders.contains(u.code),
                          title: Text(u.name),
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _graders.add(u.code);
                            } else {
                              _graders.remove(u.code);
                            }
                          }),
                        )),
                    const SizedBox(height: 10),
                    const Text('المساعدون / المتابعون',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    ...widget.assts.map((u) => CheckboxListTile(
                          value: _assts.contains(u.code),
                          title: Text(u.name),
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _assts.add(u.code);
                            } else {
                              _assts.remove(u.code);
                            }
                          }),
                        )),
                    if (widget.group != null &&
                        widget.group!.id.isNotEmpty) ...[
                      const Divider(height: 24),
                      const Text('صلاحيات التكليف',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(
                          'يمكن فصل صلاحية إجراء التصحيح عن صلاحية متابعة الأوراق.',
                          style: TextStyle(color: c.muted, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      ...widget.group!.graders.map(
                          (code) => _permRow('grader', code, widget.graders)),
                      ...widget.group!.assts.map(
                          (code) => _permRow('assistant', code, widget.assts)),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: _saving ? null : _save,
                          child: const Text(AppStrings.save),
                        ),
                        if (widget.group != null &&
                            widget.group!.id.isNotEmpty &&
                            isFull) ...[
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: _deleteGroup,
                            style: OutlinedButton.styleFrom(
                                foregroundColor: c.error),
                            child: const Text('حذف المجموعة'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _permRow(String role, String code, List<UserModel> pool) {
    final name = pool
        .firstWhere((u) => u.code == code,
            orElse: () =>
                UserModel(code: code, id: code, name: code, role: role))
        .name;
    final key = '$role:$code';
    final p = _perms[key] ?? (canGrade: true, canMonitor: true);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (role == 'grader')
            FilterChip(
              label: const Text('تصحيح'),
              selected: p.canGrade,
              onSelected: (v) => setState(
                  () => _perms[key] = (canGrade: v, canMonitor: p.canMonitor)),
            ),
          FilterChip(
            label: const Text(AppStrings.continueLabel),
            selected: p.canMonitor,
            onSelected: (v) => setState(
                () => _perms[key] = (canGrade: p.canGrade, canMonitor: v)),
          ),
          OutlinedButton(
            onPressed: () => _savePerm(role, code),
            child: const Text(AppStrings.save),
          ),
        ],
      ),
    );
  }
}
