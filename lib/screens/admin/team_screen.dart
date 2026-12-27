import 'dart:async' show unawaited;
import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../repositories/group_repository.dart';
import '../../repositories/user_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/group_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_tag.dart';
import 'user_detail_screen.dart';

class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  bool _loading = true;
  List<UserModel> _graders = [];
  List<UserModel> _assts = [];
  List<UserModel> _teachers = [];
  List<UserModel> _deputies = [];
  List<UserModel> _groupAdmins = [];
  List<GroupModel> _groups = [];

  final _nameCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  String _role = 'grader';
  final Set<String> _selectedGroups = {};
  String _createdCode = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final myRole = context.read<AuthProvider>().user?.role ?? '';
    final isAdm = AppConstants.isAdmin(myRole);
    final isFull = AppConstants.isFullAdmin(myRole);

    try {
      final res = await Future.wait([
        UserRepository.instance.byRole('grader'),
        UserRepository.instance.byRole('assistant'),
        GroupRepository.instance.groups(),
        if (isAdm) UserRepository.instance.byRole('teacher'),
        if (isFull) UserRepository.instance.byRole('deputy'),
        if (isFull) UserRepository.instance.byRole('group_admin'),
      ]);
      if (!mounted) return;
      List<UserModel> parseU(Map<String, dynamic> j) =>
          ((j['users'] as List?) ?? [])
              .whereType<Map>()
              .map((e) => UserModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();

      int idx = 3;
      setState(() {
        _graders = parseU(res[0]);
        _assts = parseU(res[1]);
        _groups = ((res[2]['groups'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => GroupModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (isAdm) _teachers = parseU(res[idx++]);
        if (isFull) {
          _deputies = parseU(res[idx++]);
          _groupAdmins = parseU(res[idx++]);
        }
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAppToast(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _addMember() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    if (_pwCtrl.text.trim().length < 6) {
      showAppToast(context, 'كلمة المرور 6 أحرف على الأقل', isError: true);
      return;
    }
    try {
      final res = await UserRepository.instance.save({
        'name': name,
        'role': _role,
        'gids': _selectedGroups.toList(),
        'pw': _pwCtrl.text,
      });
      if (!mounted) return;
      final code = (res['user']?['code'] ?? '').toString().toUpperCase();
      _nameCtrl.clear();
      _pwCtrl.clear();
      setState(() => _createdCode = code);
      showAppToast(context, 'تمت الإضافة');
      unawaited(_load());
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final myRole = context.watch<AuthProvider>().user?.role ?? '';
    final isAdm = AppConstants.isAdmin(myRole);
    final isFull = AppConstants.isFullAdmin(myRole);

    if (_loading) return const Center(child: CircularProgressIndicator());

    final sections = <(String, List<UserModel>)>[
      ('مصححون', _graders),
      ('مساعدون', _assts),
      if (isAdm) ('مدرسو المجموعات', _teachers),
      if (isFull) ...[
        ('نواب المدير', _deputies),
        ('مسؤولو المجموعات', _groupAdmins),
      ],
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            child: ExpansionTile(
              title: const Text('إضافة عضو',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                TextField(
                    controller: _nameCtrl,
                    decoration:
                        const InputDecoration(labelText: AppStrings.name)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'الدور'),
                  items: [
                    const DropdownMenuItem(
                        value: 'grader', child: Text(AppStrings.roleGrader)),
                    const DropdownMenuItem(
                        value: 'assistant',
                        child: Text(AppStrings.roleAssistant)),
                    if (isAdm)
                      const DropdownMenuItem(
                          value: 'teacher', child: Text('مدرس مجموعة')),
                    if (isFull) ...[
                      const DropdownMenuItem(
                          value: 'deputy', child: Text(AppStrings.roleDeputy)),
                      const DropdownMenuItem(
                          value: 'group_admin', child: Text('مسؤول مجموعة')),
                    ],
                  ],
                  onChanged: (v) => setState(() => _role = v ?? 'grader'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pwCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'كلمة المرور (6 أحرف على الأقل)'),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('يُضاف إلى المجموعات',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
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
                const SizedBox(height: 8),
                ElevatedButton(
                    onPressed: _addMember, child: const Text(AppStrings.add)),
                if (_createdCode.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  StatusTag('الكود: $_createdCode · كلمة المرور التي أدخلتها',
                      tone: TagTone.green),
                ],
              ],
            ),
          ),
          for (final sec in sections) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
              child: Text('${sec.$1} (${sec.$2.length})',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: c.text)),
            ),
            if (sec.$2.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Center(
                      child: Text('لا يوجد', style: TextStyle(color: c.muted))),
                ),
              )
            else
              ...sec.$2.map((u) => Card(
                    child: ListTile(
                      onTap: () async {
                        await AppNav.push(context,
                            UserDetailScreen(user: u, groups: _groups));
                        unawaited(_load());
                      },
                      title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 1),
                              decoration: BoxDecoration(
                                color: c.primarySoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(u.code.toUpperCase(),
                                  style: TextStyle(
                                      color: c.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12)),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(u.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                      subtitle: u.own
                          ? Text('خاص بمجموعة مدرسه',
                              style: TextStyle(color: c.muted))
                          : null,
                      trailing: u.locked
                          ? const StatusTag('موقوف', tone: TagTone.red)
                          : null,
                    ),
                  )),
          ],
        ],
      ),
    );
  }
}
