class UserModel {
  final String code;
  final String id;
  final String name;
  final String role;
  final String email;
  final String prov;
  final String pph;
  final String sph;
  final String gname;
  final List<String> gids;
  final bool tg;
  final bool locked;
  final int? exp;
  final int trialEnd;
  final int subEnd;
  final bool subActive;
  final String subStatus; // 'trial', 'active', 'expired'
  final int subRemainingMs;
  final bool own;
  final List<String> groups;
  final String monthlyCode;
  final String avatar;
  final bool profileCompleted;
  final bool examOverview;

  const UserModel({
    required this.code,
    required this.id,
    required this.name,
    required this.role,
    this.email = '',
    this.prov = '',
    this.pph = '',
    this.sph = '',
    this.gname = '',
    this.gids = const [],
    this.tg = false,
    this.locked = false,
    this.exp,
    this.trialEnd = 0,
    this.subEnd = 0,
    this.subActive = true,
    this.subStatus = 'active',
    this.subRemainingMs = 0,
    this.own = false,
    this.groups = const [],
    this.monthlyCode = '',
    this.avatar = '',
    this.profileCompleted = false,
    this.examOverview = false,
  });

  bool get isSubscriptionActive => role != 'student' || subActive;

  factory UserModel.fromJson(Map<String, dynamic> j) {
    return UserModel(
      code: (j['code'] ?? j['id'] ?? '').toString(),
      id: (j['id'] ?? j['code'] ?? '').toString(),
      name: (j['name'] ?? '').toString(),
      role: (j['role'] ?? 'student').toString(),
      email: (j['email'] ?? '').toString(),
      prov: (j['prov'] ?? '').toString(),
      pph: (j['pph'] ?? '').toString(),
      sph: (j['sph'] ?? '').toString(),
      gname: (j['gname'] ?? '').toString(),
      gids: (j['gids'] is List)
          ? (j['gids'] as List).map((e) => e.toString()).toList()
          : const [],
      tg: j['tg'] == true,
      locked: j['locked'] == true,
      exp: (j['exp'] as num?)?.toInt(),
      trialEnd: (j['trialEnd'] as num?)?.toInt() ?? 0,
      subEnd: (j['subEnd'] as num?)?.toInt() ?? 0,
      subActive: j['subActive'] == true,
      subStatus: (j['subStatus'] ?? 'active').toString(),
      subRemainingMs: (j['subRemainingMs'] as num?)?.toInt() ?? 0,
      own: j['own'] == true,
      groups: (j['groups'] is List)
          ? (j['groups'] as List).map((e) => e.toString()).toList()
          : const [],
      monthlyCode: (j['monthlyCode'] ?? '').toString(),
      avatar: (j['avatar'] ?? '').toString(),
      profileCompleted: j['profileCompleted'] == true,
      examOverview: j['examOverview'] == true,
    );
  }

  UserModel copyWith({
    String? name,
    String? prov,
    String? pph,
    String? sph,
    List<String>? gids,
    bool? tg,
    bool? locked,
    bool? subActive,
    String? subStatus,
    int? subRemainingMs,
    String? monthlyCode,
    String? avatar,
    bool? profileCompleted,
  }) {
    return UserModel(
      code: code,
      id: id,
      name: name ?? this.name,
      role: role,
      email: email,
      prov: prov ?? this.prov,
      pph: pph ?? this.pph,
      sph: sph ?? this.sph,
      gname: gname,
      gids: gids ?? this.gids,
      tg: tg ?? this.tg,
      locked: locked ?? this.locked,
      exp: exp,
      trialEnd: trialEnd,
      subEnd: subEnd,
      subActive: subActive ?? this.subActive,
      subStatus: subStatus ?? this.subStatus,
      subRemainingMs: subRemainingMs ?? this.subRemainingMs,
      own: own,
      groups: groups,
      monthlyCode: monthlyCode ?? this.monthlyCode,
      avatar: avatar ?? this.avatar,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      examOverview: examOverview,
    );
  }
}
