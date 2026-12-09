class GroupModel {
  final String id;
  final String name;
  final String classId;
  final String subjectId;
  final List<String> teachers;
  final List<String> graders;
  final List<String> assts;

  const GroupModel({
    required this.id,
    required this.name,
    this.classId = '',
    this.subjectId = '',
    this.teachers = const [],
    this.graders = const [],
    this.assts = const [],
  });

  factory GroupModel.fromJson(Map<String, dynamic> j) => GroupModel(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        classId: (j['classId'] ?? '').toString(),
        subjectId: (j['subjectId'] ?? '').toString(),
        teachers: (j['teachers'] is List)
            ? (j['teachers'] as List).map((e) => e.toString()).toList()
            : const [],
        graders: (j['graders'] is List)
            ? (j['graders'] as List).map((e) => e.toString()).toList()
            : const [],
        assts: (j['assts'] is List)
            ? (j['assts'] as List).map((e) => e.toString()).toList()
            : const [],
      );
}

class MetaItem {
  final String id;
  final String name;
  final String code;

  const MetaItem({required this.id, required this.name, this.code = ''});

  factory MetaItem.fromJson(Map<String, dynamic> j) => MetaItem(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
      );
}

class AssignmentPerm {
  final String user;
  final String role;
  final bool canGrade;
  final bool canMonitor;

  const AssignmentPerm({
    required this.user,
    required this.role,
    this.canGrade = true,
    this.canMonitor = true,
  });

  factory AssignmentPerm.fromJson(Map<String, dynamic> j) => AssignmentPerm(
        user: (j['user'] ?? '').toString(),
        role: (j['role'] ?? '').toString(),
        canGrade: j['canGrade'] != false,
        canMonitor: j['canMonitor'] != false,
      );
}
