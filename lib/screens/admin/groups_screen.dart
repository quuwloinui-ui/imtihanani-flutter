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
import 'group_detail_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  bool _loading = true;
  List<GroupModel> _groups = [];
  List<UserModel> _students = [];
  List<UserModel> _graders = [];
  List<UserModel> _assts = [];
  List<UserModel> _teachers = [];
  List<MetaItem> _classes = [];
  List<MetaItem> _subjects = [];

  final _metaNameCtrl = TextEditingController();
  final _metaCodeCtrl = TextEditingController();
  String _metaType = 'cl';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _metaNameCtrl.dispose();
    _metaCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final role = context.read<AuthProvider>().user?.role ?? '';
    final isAdm = AppConstants.isAdmin(role);
    try {
      final reqs = <Future<Map<String, dynamic>>>[
        GroupRepository.instance.groups(),
        UserRepository.instance.byRole('student'),
        UserRepository.instance.byRole('grader'),
        UserRepository.instance.byRole('assistant'),
        if (isAdm) UserRepository.instance.byRole('teacher'),
        if (isAdm) GroupRepository.instance.classes(),
        if (isAdm) GroupRepository.instance.subjects(),
      ];
      final res = await Future.wait(reqs);
      if (!mounted) return;
      List<UserModel> parseU(Map<String, dynamic> j) =>
          ((j['users'] as List?) ?? [])
              .whereType<Map>()
              .map((e) => UserModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();

      int idx = 4;
      setState(() {
        _groups = ((res[0]['groups'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => GroupModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _students = parseU(res[1]);
        _graders = parseU(res[2]);
        _assts = parseU(res[3]);
        if (isAdm) {
          _teachers = parseU(res[idx++]);
          _classes = ((res[idx++]['classes'] as List?) ?? [])
              .whereType<Map>()
              .map((e) => MetaItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          _subjects = ((res[idx++]['subjects'] as List?) ?? [])
              .whereType<Map>()
              .map((e) => MetaItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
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

  Future<void> _addMeta() async {
    final name = _metaNameCtrl.text.trim();
    if (name.isEmpty) {
      showAppToast(context, 'اكتب الاسم', isError: true);
      return;
    }
    try {
      await GroupRepository.instance.saveMeta(_metaType == 'cl', {
        'name': name,
        'code': _metaCodeCtrl.text.trim(),
      });
      _metaNameCtrl.clear();
      _metaCodeCtrl.clear();
      if (mounted) showAppToast(context, 'تمت الإضافة');
      unawaited(_load());
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _delMeta(String type, String id) async {
    try {
      await GroupRepository.instance.deleteMeta(type == 'cl', {'id': id});
      if (mounted) showAppToast(context, AppStrings.deleted);
      unawaited(_load());
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  String _userNames(List<UserModel> pool, List<String> codes) => codes
      .map((c) => pool
          .firstWhere((u) => u.code == c || u.id == c,
              orElse: () =>
                  const UserModel(code: '', id: '', name: '', role: ''))
          .name)
      .where((n) => n.isNotEmpty)
      .join('، ');

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? '';
    final isAdm = AppConstants.isAdmin(role);

    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (isAdm)
            Card(
              child: ExpansionTile(
                title: const Text('إدارة الصفوف والمواد',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                children: [
                  TextField(
                      controller: _metaNameCtrl,
                      decoration: const InputDecoration(
                          hintText: 'اسم الصف أو المادة')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                            controller: _metaCodeCtrl,
                            decoration:
                                const InputDecoration(hintText: 'رمز اختياري')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _metaType,
                          items: const [
                            DropdownMenuItem(
                                value: 'cl', child: Text('صف دراسي')),
                            DropdownMenuItem(value: 'sb', child: Text('مادة')),
                          ],
                          onChanged: (v) =>
                              setState(() => _metaType = v ?? 'cl'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                          onPressed: _addMeta,
                          child: const Text(AppStrings.add)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('الصفوف',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                            ..._classes.map((x) => Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: Text(x.name)),
                                    IconButton(
                                      icon: Icon(Icons.delete_outline,
                                          color: c.error, size: 18),
                                      onPressed: () => _delMeta('cl', x.id),
                                    ),
                                  ],
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('المواد',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                            ..._subjects.map((x) => Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: Text(x.name)),
                                    IconButton(
                                      icon: Icon(Icons.delete_outline,
                                          color: c.error, size: 18),
                                      onPressed: () => _delMeta('sb', x.id),
                                    ),
                                  ],
                                )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (isAdm)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ElevatedButton(
                onPressed: () async {
                  await AppNav.push(
                      context,
                      GroupDetailScreen(
                        classes: _classes,
                        subjects: _subjects,
                        teachers: _teachers,
                        graders: _graders,
                        assts: _assts,
                      ));
                  unawaited(_load());
                },
                child: const Text('+ مجموعة جديدة'),
              ),
            ),
          if (_groups.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    isAdm
                        ? 'لا توجد مجموعات. أنشئ مجموعة وحدد لها مدرساً ومصححين.'
                        : 'لم تُسند إليك مجموعة بعد.',
                    style: TextStyle(color: c.muted),
                  ),
                ),
              ),
            )
          else
            ..._groups.map((g) {
              final clName = _classes
                  .firstWhere((x) => x.id == g.classId,
                      orElse: () => const MetaItem(id: '', name: 'بدون صف'))
                  .name;
              final sbName = _subjects
                  .firstWhere((x) => x.id == g.subjectId,
                      orElse: () => const MetaItem(id: '', name: 'بدون مادة'))
                  .name;
              final tNames = _userNames(_teachers, g.teachers);
              final gNames = _userNames(_graders, g.graders);
              final stuCount =
                  _students.where((r) => r.gids.contains(g.id)).length;

              return Card(
                child: ListTile(
                  onTap: () async {
                    await AppNav.push(
                        context,
                        GroupDetailScreen(
                          group: g,
                          classes: _classes,
                          subjects: _subjects,
                          teachers: _teachers,
                          graders: _graders,
                          assts: _assts,
                        ));
                    unawaited(_load());
                  },
                  title: Text(g.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '$clName · $sbName · المدرس: ${tNames.isEmpty ? "—" : tNames} · المصححون: ${gNames.isEmpty ? "—" : gNames}',
                    style: TextStyle(color: c.muted, fontSize: 12.5),
                  ),
                  trailing: StatusTag('$stuCount طالب'),
                ),
              );
            }),
        ],
      ),
    );
  }
}
