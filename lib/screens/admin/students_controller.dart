import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../models/group_model.dart';
import '../../models/user_model.dart';
import '../../repositories/group_repository.dart';
import '../../repositories/user_repository.dart';

class StudentsController extends ChangeNotifier {
  StudentsController({
    required this.userRole,
    required this.onMessage,
    UserRepository? userRepository,
    GroupRepository? groupRepository,
  })  : _userRepo = userRepository ?? UserRepository.instance,
        _groupRepo = groupRepository ?? GroupRepository.instance;

  final String userRole;
  final void Function(String message, {bool isError}) onMessage;
  final UserRepository _userRepo;
  final GroupRepository _groupRepo;

  bool loading = true;
  bool adding = false;
  List<UserModel> students = [];
  List<GroupModel> groups = [];
  String groupFilter = '';
  String search = '';
  final Set<String> selectedGroups = {};
  String bulkOutput = '';
  List<UserModel> foundStudents = [];
  String targetGroupId = '';
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  List<UserModel> get filteredStudents {
    return students.where((r) {
      if (groupFilter.isNotEmpty && !r.gids.contains(groupFilter)) return false;
      if (search.isEmpty) return true;
      return r.name.contains(search) ||
          r.code.toUpperCase().contains(search.toUpperCase());
    }).toList();
  }

  String groupName(String gid) => groups
      .firstWhere((g) => g.id == gid,
          orElse: () => const GroupModel(id: '', name: ''))
      .name;

  void setGroupFilter(String value) {
    groupFilter = value;
    _notify();
  }

  void setSearch(String value) {
    search = value.trim();
    _notify();
  }

  void setTargetGroupId(String value) {
    targetGroupId = value;
    _notify();
  }

  void toggleSelectedGroup(String gid, bool selected) {
    if (selected) {
      selectedGroups.add(gid);
    } else {
      selectedGroups.remove(gid);
    }
    _notify();
  }

  Future<void> load({bool fresh = false}) async {
    loading = true;
    _notify();
    try {
      final results = await Future.wait([
        _userRepo.byRole('student', fresh: fresh),
        _groupRepo.groups(),
      ]);
      if (_disposed) return;
      final users = ((results[0]['users'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => UserModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final loadedGroups = ((results[1]['groups'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => GroupModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (AppConstants.isTeacherScope(userRole) &&
          loadedGroups.length == 1 &&
          selectedGroups.isEmpty) {
        selectedGroups.add(loadedGroups.first.id);
      }
      students = users;
      groups = loadedGroups;
      loading = false;
      _notify();
    } catch (e) {
      if (_disposed) return;
      loading = false;
      _notify();
      onMessage(e.toString(), isError: true);
    }
  }

  Future<void> autoAssign() async {
    try {
      final res = await _userRepo.autoAssign();
      if (_disposed) return;
      final n = (res['assigned'] as num?)?.toInt() ?? 0;
      onMessage(
        n > 0 ? 'تم توزيع $n طالب على المصححين' : 'كل الطلاب لديهم مصحح مسبقاً',
      );
      await load(fresh: true);
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    }
  }

  Future<bool> addSingle({
    required String name,
    required String code,
    required String prov,
    required String pph,
    required String sph,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      onMessage('اكتب الاسم', isError: true);
      return false;
    }
    adding = true;
    _notify();
    try {
      final res = await _userRepo.save({
        'name': trimmed,
        'role': 'student',
        'code': code.trim(),
        'prov': prov.trim(),
        'pph': pph.trim(),
        'sph': sph.trim(),
        'gids': selectedGroups.toList(),
      });
      if (_disposed) return false;
      final createdCode = (res['user']?['code'] ?? '').toString().toUpperCase();
      onMessage('الكود: $createdCode');
      await load(fresh: true);
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        adding = false;
        _notify();
      }
    }
  }

  Future<void> addBulk(String rawText) async {
    final lines = rawText
        .split('\n')
        .map((l) => l.split(RegExp(r'[,،\t]')).map((s) => s.trim()).toList())
        .where((p) => p.isNotEmpty && p[0].isNotEmpty)
        .map((p) => {
              'name': p[0],
              'prov': p.length > 1 ? p[1] : '',
              'pph': p.length > 2 ? p[2] : '',
              'sph': p.length > 3 ? p[3] : '',
            })
        .toList();
    if (lines.isEmpty) return;

    try {
      final created = <Map<String, dynamic>>[];
      for (int i = 0; i < lines.length; i += 400) {
        final end = (i + 400).clamp(0, lines.length);
        if (!_disposed) onMessage('جارٍ الإنشاء… $end/${lines.length}');
        final res = await _userRepo.bulkImport({
          'names': lines.sublist(i, end),
          'gids': selectedGroups.toList(),
        });
        final users = (res['users'] as List?) ?? [];
        created.addAll(
            users.whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
      }
      if (_disposed) return;
      bulkOutput = created
          .map((u) =>
              '${(u['code'] ?? '').toString().toUpperCase()}\t${u['name'] ?? ''}')
          .join('\n');
      _notify();
      await load(fresh: true);
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    }
  }

  Future<void> findExisting(String query) async {
    try {
      final res = await _userRepo.findStudent(query.trim());
      if (_disposed) return;
      foundStudents = ((res['users'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => UserModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      _notify();
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    }
  }

  Future<void> addExistingToGroup(String code) async {
    if (targetGroupId.isEmpty) {
      onMessage('اختر المجموعة أولاً', isError: true);
      return;
    }
    try {
      await _userRepo.setGroups({
        'code': code,
        'add': [targetGroupId],
      });
      if (_disposed) return;
      onMessage('تمت الإضافة للمجموعة');
      foundStudents = [];
      _notify();
      await load(fresh: true);
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    }
  }

  Future<void> toggleLock(UserModel u) async {
    final nextLock = !u.locked;
    try {
      await _userRepo.edit({'code': u.code, 'lock': nextLock});
      if (_disposed) return;
      onMessage(
        nextLock ? AppStrings.codeLocked : 'تم تفعيل الكود لمدة شهر جديد',
      );
      await load(fresh: true);
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
