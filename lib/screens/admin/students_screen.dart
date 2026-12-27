import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_tag.dart';
import 'students_controller.dart';
import 'user_detail_screen.dart';
import 'widgets/students_sections.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  late final StudentsController _ctrl;
  final _nameCtrl = TextEditingController();
  final _provCtrl = TextEditingController();
  final _pphCtrl = TextEditingController();
  final _sphCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _bulkCtrl = TextEditingController();
  final _findCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final role = context.read<AuthProvider>().user?.role ?? '';
    _ctrl = StudentsController(
      userRole: role,
      onMessage: (msg, {isError = false}) {
        if (mounted) showAppToast(context, msg, isError: isError);
      },
    )..load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _nameCtrl.dispose();
    _provCtrl.dispose();
    _pphCtrl.dispose();
    _sphCtrl.dispose();
    _codeCtrl.dispose();
    _bulkCtrl.dispose();
    _findCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAutoAssign() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('توزيع تلقائي'),
        content: const Text(
            'سيتم توزيع الطلاب الذين ليس لهم مصحح على المصححين بالتساوي. متابعة؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(AppStrings.continueLabel)),
        ],
      ),
    );
    if (ok == true) {
      await _ctrl.autoAssign();
    }
  }

  Future<void> _handleAddSingle() async {
    final ok = await _ctrl.addSingle(
      name: _nameCtrl.text,
      code: _codeCtrl.text,
      prov: _provCtrl.text,
      pph: _pphCtrl.text,
      sph: _sphCtrl.text,
    );
    if (ok) {
      _nameCtrl.clear();
      _provCtrl.clear();
      _pphCtrl.clear();
      _sphCtrl.clear();
      _codeCtrl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? '';
    final isMgr = AppConstants.isManager(role);
    final isAdm = AppConstants.isAdmin(role);
    final canCap = AppConstants.canToggleLock(role);

    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        if (_ctrl.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        final filtered = _ctrl.filteredStudents;

        return RefreshIndicator(
          onRefresh: () => _ctrl.load(fresh: true),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Card(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('الطلاب: ${_ctrl.students.length}',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: c.text)),
                      Text(
                        'مربوط بتليكرام: ${_ctrl.students.where((r) => r.tg).length}',
                        style: TextStyle(color: c.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              if (isAdm)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: OutlinedButton(
                    onPressed: _confirmAutoAssign,
                    child: const Text(
                        '⚖️ توزيع الطلاب غير المسندين على المصححين تلقائياً'),
                  ),
                ),
              if (isMgr) ...[
                AddStudentSection(
                  colors: c,
                  controller: _ctrl,
                  nameCtrl: _nameCtrl,
                  provCtrl: _provCtrl,
                  pphCtrl: _pphCtrl,
                  sphCtrl: _sphCtrl,
                  codeCtrl: _codeCtrl,
                  bulkCtrl: _bulkCtrl,
                  onAddSingle: _handleAddSingle,
                  onAddBulk: () => _ctrl.addBulk(_bulkCtrl.text),
                ),
                AddExistingStudentSection(
                  colors: c,
                  controller: _ctrl,
                  findCtrl: _findCtrl,
                ),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _ctrl.groupFilter,
                        items: [
                          const DropdownMenuItem(
                              value: '', child: Text('كل المجموعات')),
                          ..._ctrl.groups.map((g) => DropdownMenuItem(
                              value: g.id, child: Text(g.name))),
                        ],
                        onChanged: (v) => _ctrl.setGroupFilter(v ?? ''),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: const InputDecoration(
                            hintText: 'بحث بالاسم أو الكود'),
                        onChanged: _ctrl.setSearch,
                      ),
                    ],
                  ),
                ),
              ),
              ...filtered.take(150).map((r) {
                final gNames = r.gids
                    .map(_ctrl.groupName)
                    .where((n) => n.isNotEmpty)
                    .toList();
                return StudentListTileCard(
                  colors: c,
                  student: r,
                  groupNames: gNames,
                  canCap: canCap,
                  onToggleLock: () => _ctrl.toggleLock(r),
                  onTap: isMgr
                      ? () async {
                          await AppNav.push(
                            context,
                            UserDetailScreen(user: r, groups: _ctrl.groups),
                          );
                          await _ctrl.load(fresh: true);
                        }
                      : null,
                );
              }),
              if (filtered.length > 150)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'يعرض أول 150، استعمل البحث',
                    style: TextStyle(color: c.muted),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
