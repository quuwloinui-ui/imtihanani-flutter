import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/status_tag.dart';

class StudyRoomScreen extends StatefulWidget {
  const StudyRoomScreen({super.key});

  @override
  State<StudyRoomScreen> createState() => _StudyRoomScreenState();
}

class _StudyRoomScreenState extends State<StudyRoomScreen> {
  final _friendIdCtrl = TextEditingController();
  final _roomTitleCtrl = TextEditingController(text: 'غرفة دراسة مركّزة');

  bool _loading = true;
  bool _busy = false;
  Timer? _tickTimer;
  Timer? _pollTimer;
  int _nowMs = DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> _stats = const {};
  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _incomingRequests = [];
  final Set<String> _selectedFriendCodes = {};

  Map<String, dynamic>? _activeRoom;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _pollTimer?.cancel();
    _friendIdCtrl.dispose();
    _roomTitleCtrl.dispose();
    super.dispose();
  }

  void _syncPolling() {
    _pollTimer?.cancel();
    if (_activeRoom != null && _activeRoom!['status'] != 'finished') {
      _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        _pollActiveRoom();
      });
    }
  }

  Future<void> _pollActiveRoom() async {
    final id = (_activeRoom?['id'] ?? '').toString();
    if (id.isEmpty) return;
    try {
      final res = await QuizRepository.instance.studyRoomStatus(id);
      if (!mounted) return;
      final r = res['room'];
      if (r is Map) {
        final roomMap = Map<String, dynamic>.from(r);
        setState(() {
          _activeRoom = roomMap;
        });
        if (roomMap['status'] == 'finished') {
          _pollTimer?.cancel();
          _loadAll(silent: true);
        }
      }
    } catch (_) {}
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        QuizRepository.instance.studyRooms(),
        QuizRepository.instance.friends(),
        QuizRepository.instance.friendRequests(),
      ]);
      if (!mounted) return;
      final sr = results[0];
      final fr = results[1];
      final reqs = results[2];

      final roomsList = ((sr['rooms'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final myCode = (context.read<AuthProvider>().user?.code ?? '').toLowerCase();
      Map<String, dynamic>? current;
      for (final r in roomsList) {
        if (r['status'] == 'finished') continue;
        final members = ((r['members'] as List?) ?? []).whereType<Map>();
        final me = members.cast<Map?>().firstWhere(
              (m) => (m?['code'] ?? '').toString().toLowerCase() == myCode,
              orElse: () => null,
            );
        if (me != null && me['status'] == 'active') {
          current = r;
          break;
        }
      }

      setState(() {
        _rooms = roomsList;
        _stats = (sr['stats'] is Map)
            ? Map<String, dynamic>.from(sr['stats'])
            : const {};
        _friends = ((fr['friends'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _incomingRequests = ((reqs['incoming'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (current != null || _activeRoom?['status'] != 'finished') {
          _activeRoom = current;
        }
        _loading = false;
      });
      _syncPolling();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      if (!silent) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _sendFriendRequest() async {
    final code = _friendIdCtrl.text.trim();
    if (code.isEmpty) {
      showAppToast(context, 'أدخل معرف (ID) الصديق أولاً', isError: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await QuizRepository.instance.requestFriend(code);
      if (!mounted) return;
      _friendIdCtrl.clear();
      showAppToast(context, 'تم إرسال طلب الصداقة ✓');
      await _loadAll(silent: true);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respondFriend(String fromCode, bool accept) async {
    setState(() => _busy = true);
    try {
      await QuizRepository.instance.respondFriendRequest(fromCode, accept);
      if (!mounted) return;
      showAppToast(context, accept ? 'تمت الموافقة على الصداقة ✓' : 'تم رفض الطلب');
      await _loadAll(silent: true);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createGroupRoom() async {
    if (_selectedFriendCodes.isEmpty) {
      showAppToast(context, 'اختر صديقاً واحداً على الأقل (حتى 4 أصدقاء)',
          isError: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.createStudyRoom({
        'title': _roomTitleCtrl.text.trim().isEmpty
            ? 'غرفة دراسة مركّزة'
            : _roomTitleCtrl.text.trim(),
        'friendCodes': _selectedFriendCodes.toList(),
      });
      if (!mounted) return;
      final r = res['room'];
      if (r is Map) {
        setState(() {
          _activeRoom = Map<String, dynamic>.from(r);
          _selectedFriendCodes.clear();
        });
        _syncPolling();
        showAppToast(context, 'تم إنشاء الغرفة وإرسال الدعوات للأصدقاء ✓');
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startRandom1v1() async {
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.randomStudyRoom();
      if (!mounted) return;
      final r = res['room'];
      if (r is Map) {
        setState(() => _activeRoom = Map<String, dynamic>.from(r));
        _syncPolling();
        final matched = res['matched'] == true;
        showAppToast(
          context,
          matched
              ? 'تم العثور على شريك دراسة 1v1! بدأ العداد ⏱'
              : 'جاري البحث عن طالب 1v1 للدراسة معك…',
        );
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respondRoomInvite(String roomId, bool accept) async {
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.respondStudyRoom(roomId, accept);
      if (!mounted) return;
      final r = res['room'];
      if (accept && r is Map) {
        setState(() => _activeRoom = Map<String, dynamic>.from(r));
        _syncPolling();
        showAppToast(context, 'تم قبول الدعوة ودخول غرفة الدراسة ⏱');
      } else {
        showAppToast(context, 'تم رفض دعوة الغرفة');
        await _loadAll(silent: true);
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveActiveRoom() async {
    final id = (_activeRoom?['id'] ?? '').toString();
    if (id.isEmpty) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.leaveStudyRoom(id);
      if (!mounted) return;
      _pollTimer?.cancel();
      final r = res['room'];
      if (r is Map) {
        setState(() => _activeRoom = Map<String, dynamic>.from(r));
      }
      await _loadAll(silent: true);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _formatDuration(int totalSec) {
    final s = totalSec < 0 ? 0 : totalSec;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(h)}:${two(m)}:${two(sec)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final myCode = (context.watch<AuthProvider>().user?.code ?? '').toLowerCase();
    final myDisplayId = myCode.toUpperCase();

    final roomInvites = _rooms.where((r) {
      if (r['status'] == 'finished') return false;
      final members = ((r['members'] as List?) ?? []).whereType<Map>();
      return members.any((m) =>
          (m['code'] ?? '').toString().toLowerCase() == myCode &&
          m['status'] == 'invited');
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          // ─── إحصائيات الطالب ومعرفه ───
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [c.primarySoft, c.surface],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.timer_rounded, color: c.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'غرفة الدراسة أونلاين (عداد وإحصائيات)',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                            color: c.text),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: myDisplayId));
                        showAppToast(context, 'تم نسخ معرفك: $myDisplayId');
                      },
                      child: StatusTag('ID: $myDisplayId 📋', tone: TagTone.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'ادرس مع أصدقائك (حتى 5 طلاب) أو 1v1 عشوائي — بدون دردشة، فقط عداد وإحصائيات. من يخرج أخيراً يفوز 🏆',
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _StatPill(
                      label: 'الانتصارات',
                      value: '${_stats['wins'] ?? 0} 🏆',
                      colors: c,
                    ),
                    const SizedBox(width: 8),
                    _StatPill(
                      label: 'دقائق الدراسة',
                      value: '${_stats['totalMinutes'] ?? 0} د',
                      colors: c,
                    ),
                    const SizedBox(width: 8),
                    _StatPill(
                      label: 'الغرف المكتملة',
                      value: '${_stats['totalRooms'] ?? 0}',
                      colors: c,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // ─── الغرفة النشطة / المنتظرة / المنتهية للتو ───
            if (_activeRoom != null) ...[
              _buildActiveRoomCard(c, _activeRoom!, myCode),
              const SizedBox(height: 12),
            ],

            // ─── دعوات الغرف (موافقة قبل الدخول) ───
            if (roomInvites.isNotEmpty) ...[
              Card(
                color: c.primarySoft,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '📩 دعوات غرف الدراسة (بانتظار موافقتك)',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: c.text),
                      ),
                      const SizedBox(height: 8),
                      ...roomInvites.map((inv) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (inv['title'] ?? 'غرفة دراسة')
                                            .toString(),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                      Text(
                                        'من: ${inv['hostName']} (${(inv['members'] as List?)?.length ?? 1} طلاب)',
                                        style: TextStyle(
                                            fontSize: 12, color: c.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'رفض',
                                  onPressed: _busy
                                      ? null
                                      : () => _respondRoomInvite(
                                          inv['id'].toString(), false),
                                  icon: Icon(Icons.close_rounded, color: c.no),
                                ),
                                ElevatedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _respondRoomInvite(
                                          inv['id'].toString(), true),
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                  ),
                                  child: const Text('موافقة ودخول'),
                                ),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // ─── أزرار البدء (عندما لا توجد غرفة نشطة) ───
            if (_activeRoom == null || _activeRoom!['status'] == 'finished') ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '🎲 دراسة عشوائية 1v1',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: c.text),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'إذا لم يتوفر أصدقاء الآن، ابحث تلقائياً عن طالب آخر لدراسة 1v1 ومن يخرج أخيراً يفوز.',
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _busy ? null : _startRandom1v1,
                        icon: const Icon(Icons.bolt_rounded),
                        label: const Text('بحث عشوائي 1v1 الآن'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '👥 غرفة مع الأصدقاء (حتى 5 طلاب)',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: c.text),
                            ),
                          ),
                          StatusTag('${_selectedFriendCodes.length}/4 أصدقاء',
                              tone: TagTone.primary),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _roomTitleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'عنوان الغرفة (اختياري)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_friends.isEmpty)
                        Text(
                          'أضف أصدقاءك بالأسفل أولاً ثم اختر حتى 4 أصدقاء لبدء الغرفة.',
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        )
                      else ...[
                        Text(
                          'اختر الأصدقاء للدعوة (يتطلب موافقتهم قبل الدخول):',
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _friends.map((f) {
                            final code = (f['code'] ?? '').toString();
                            final selected = _selectedFriendCodes.contains(code);
                            return FilterChip(
                              selected: selected,
                              label: Text('${f['name']} (${code.toUpperCase()})'),
                              onSelected: (v) {
                                setState(() {
                                  if (v) {
                                    if (_selectedFriendCodes.length >= 4) {
                                      showAppToast(context,
                                          'الحد الأقصى 5 طلاب بالغرفة (أنت + 4 أصدقاء)',
                                          isError: true);
                                    } else {
                                      _selectedFriendCodes.add(code);
                                    }
                                  } else {
                                    _selectedFriendCodes.remove(code);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: _busy ? null : _createGroupRoom,
                          icon: const Icon(Icons.groups_rounded),
                          label: const Text('إنشاء الغرفة وإرسال الدعوات'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // ─── الأصدقاء وطلبات الصداقة ───
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '🤝 الأصدقاء وطلبات الصداقة',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: c.text),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _friendIdCtrl,
                            decoration: const InputDecoration(
                              hintText: 'أدخل معرف الصديق (ID) لإرسال طلب…',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _busy ? null : _sendFriendRequest,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          child: const Text('إضافة'),
                        ),
                      ],
                    ),
                    if (_incomingRequests.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'طلبات صداقة واردة (${_incomingRequests.length})',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: c.primary),
                      ),
                      const SizedBox(height: 6),
                      ..._incomingRequests.map((req) {
                        final code = (req['code'] ?? '').toString();
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.person_add_alt_1_rounded),
                          title: Text('${req['name']} (${code.toUpperCase()})'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'رفض',
                                onPressed: _busy
                                    ? null
                                    : () => _respondFriend(code, false),
                                icon: Icon(Icons.close_rounded, color: c.no),
                              ),
                              IconButton(
                                tooltip: 'موافقة',
                                onPressed: _busy
                                    ? null
                                    : () => _respondFriend(code, true),
                                icon: Icon(Icons.check_circle_rounded,
                                    color: c.ok),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    if (_friends.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'قائمة أصدقائك (${_friends.length})',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: c.muted),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _friends
                            .map((f) => Chip(
                                  avatar: const Icon(Icons.person_rounded,
                                      size: 16),
                                  label: Text(
                                      '${f['name']} (${(f['code'] ?? '').toString().toUpperCase()})'),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ─── سجل الغرف السابقة ───
            if (_rooms.any((r) => r['status'] == 'finished')) ...[
              const SizedBox(height: 12),
              Text(
                '📊 سجل غرف الدراسة السابقة',
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14.5, color: c.text),
              ),
              const SizedBox(height: 8),
              ..._rooms.where((r) => r['status'] == 'finished').take(8).map((r) {
                final winner = (r['winnerName'] ?? '').toString();
                final wonByMe =
                    (r['winnerCode'] ?? '').toString().toLowerCase() == myCode;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      wonByMe ? Icons.emoji_events_rounded : Icons.timer_off_rounded,
                      color: wonByMe ? c.gold : c.muted,
                    ),
                    title: Text((r['title'] ?? 'غرفة دراسة').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(winner.isNotEmpty
                        ? '🏆 الفائز (خرج أخيراً): $winner'
                        : 'انتهت الجلسة'),
                    trailing: StatusTag(
                      wonByMe ? 'فزت 🏆' : 'منتهية',
                      tone: wonByMe ? TagTone.green : TagTone.neutral,
                    ),
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildActiveRoomCard(
      AppThemeColors c, Map<String, dynamic> room, String myCode) {
    final status = (room['status'] ?? 'waiting').toString();
    final startedAt = (room['startedAt'] as num?)?.toInt();
    final elapsedSec = (status == 'active' && startedAt != null)
        ? ((_nowMs - startedAt) / 1000).floor().clamp(0, 86400)
        : 0;
    final members = ((room['members'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final winnerName = (room['winnerName'] ?? '').toString();
    final wonByMe =
        (room['winnerCode'] ?? '').toString().toLowerCase() == myCode;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusTag(
                  status == 'active'
                      ? 'قيد الدراسة 🟢'
                      : (status == 'waiting' ? 'بانتظار الدخول ⏳' : 'انتهت 🏁'),
                  tone: status == 'active'
                      ? TagTone.green
                      : (status == 'waiting' ? TagTone.orange : TagTone.primary),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (room['title'] ?? 'غرفة دراسة').toString(),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: c.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.border),
              ),
              child: Column(
                children: [
                  Text(
                    status == 'waiting'
                        ? (room['mode'] == 'random1v1'
                            ? 'جاري البحث عن منافس 1v1…'
                            : 'بانتظار موافقة الأصدقاء…')
                        : (status == 'finished'
                            ? (winnerName.isNotEmpty
                                ? (wonByMe
                                    ? '🏆 مبروك! أنت الفائز (بقيت أخيراً)'
                                    : '🏆 الفائز: $winnerName')
                                : 'انتهت جلسة الدراسة')
                            : 'عداد الدراسة المباشر'),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: status == 'finished' && wonByMe
                            ? c.ok
                            : c.muted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatDuration(elapsedSec),
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'المشاركون (${members.length}/${room['maxMembers'] ?? 5})',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13.5, color: c.text),
            ),
            const SizedBox(height: 8),
            ...members.map((m) {
              final mStatus = (m['status'] ?? '').toString();
              final joinedAt = (m['joinedAt'] as num?)?.toInt();
              final mSec = mStatus == 'active' && status == 'active' && joinedAt != null
                  ? ((_nowMs - joinedAt) / 1000).floor().clamp(0, 86400)
                  : ((m['durationSec'] as num?)?.toInt() ?? 0);
              final statusLabel = switch (mStatus) {
                'active' => 'يدرس الآن 🟢',
                'invited' => 'بانتظار الموافقة ⏳',
                'rejected' => 'رفض الدعوة ❌',
                'left' => 'غادر الغرفة 🚪',
                _ => mStatus,
              };
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: c.bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m['name']}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            statusLabel,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    StatusTag(_formatDuration(mSec), tone: TagTone.primary),
                  ],
                ),
              );
            }),
            const SizedBox(height: 10),
            if (status != 'finished')
              OutlinedButton.icon(
                onPressed: _busy ? null : _leaveActiveRoom,
                icon: Icon(Icons.logout_rounded, color: c.no),
                label: Text(
                  status == 'waiting' ? 'إلغاء والرجوع' : 'خروج من الغرفة',
                  style: TextStyle(color: c.no, fontWeight: FontWeight.w700),
                ),
              )
            else
              ElevatedButton(
                onPressed: () => setState(() => _activeRoom = null),
                child: const Text('إغلاق وبدء غرفة جديدة'),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.colors,
  });
  final String label;
  final String value;
  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: colors.primary),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, color: colors.muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
