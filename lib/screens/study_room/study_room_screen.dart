import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/data/subject_notes_2027.dart';
import '../../core/storage/achievements_service.dart';
import '../../core/storage/prefs_storage.dart';
import '../../core/storage/study_streak_service.dart';
import '../../widgets/celebration_overlay.dart';
import '../../core/theme/app_theme.dart';
import '../notes/subject_notes_screen.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/skeleton_loader.dart';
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
  Set<String> _hiddenRoomIds = {};

  Map<String, dynamic>? _activeRoom;

  static const String _hiddenRoomsKey = 'study_room_hidden_ids_v1';

  Set<String> _loadHiddenRoomIds() {
    final raw = PrefsStorage.getString(_hiddenRoomsKey);
    if (raw.isEmpty) return {};
    try {
      final list = jsonDecode(raw);
      if (list is List) return list.map((e) => e.toString()).toSet();
    } catch (_) { /* non-fatal fallback */ }
    return {};
  }

  Future<void> _hideFinishedRoom(String roomId) async {
    setState(() => _hiddenRoomIds.add(roomId));
    await PrefsStorage.setString(_hiddenRoomsKey, jsonEncode(_hiddenRoomIds.toList()));
  }

  Future<void> _clearAllFinishedRooms() async {
    final ids = _rooms
        .where((r) => r['status'] == 'finished')
        .map((r) => (r['id'] ?? '').toString())
        .where((id) => id.isNotEmpty);
    setState(() => _hiddenRoomIds.addAll(ids));
    await PrefsStorage.setString(_hiddenRoomsKey, jsonEncode(_hiddenRoomIds.toList()));
  }

  (String winnerName, String winnerCode) _resolveWinner(Map<String, dynamic> room) {
    var wName = (room['winnerName'] ?? '').toString().trim();
    var wCode = (room['winnerCode'] ?? '').toString().trim();
    if (wName.isNotEmpty || wCode.isNotEmpty) return (wName, wCode);
    final members = ((room['members'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (members.isEmpty) return ('', '');
    // Prefer member who stayed (not left) or left last / highest duration
    members.sort((a, b) {
      final aActive = (a['status'] ?? '') != 'left' ? 1 : 0;
      final bActive = (b['status'] ?? '') != 'left' ? 1 : 0;
      if (aActive != bActive) return bActive.compareTo(aActive);
      final aLeft = (a['leftAtMs'] as num?)?.toInt() ?? 0;
      final bLeft = (b['leftAtMs'] as num?)?.toInt() ?? 0;
      if (aLeft != bLeft) return bLeft.compareTo(aLeft);
      final aDur = (a['durationSec'] as num?)?.toInt() ?? 0;
      final bDur = (b['durationSec'] as num?)?.toInt() ?? 0;
      return bDur.compareTo(aDur);
    });
    final top = members.first;
    return ((top['name'] ?? '').toString().trim(), (top['code'] ?? '').toString().trim());
  }

  // ─── وضع الدراسة الفردية (ادرس وحدك) ───
  bool _soloTab = true;
  bool _showMethodSteps = false;
  int _selectedMethodIdx = 0;
  int _customStudyMins = 35;
  int _customBreakMins = 7;
  bool _soloRunning = false;
  bool _soloIsBreak = false;
  int _soloRemainingSec = 25 * 60;
  int _soloCompletedSessions = 0;
  int _soloTotalMinutes = 0;
  String _soloSubject = kSevenSubjects.first;

  static const List<Map<String, dynamic>> _studyMethods = [
    {
      'id': 'pomo_25',
      'title': 'بومودورو 25 / 5',
      'badge': 'الأكثر شيوعاً',
      'study': 25,
      'break': 5,
      'desc': '25 دقيقة تركيز تام تعقبها 5 دقائق استراحة لتجديد النشاط الذهني.',
      'steps': [
        'اختر موضوعاً واحداً محدداً من المادة.',
        'أبعد الهاتف أو ضعه على الصامت لمدة 25 دقيقة.',
        'عند الرنين خذ 5 دقائق راحة بعيداً عن الشاشة.',
      ],
    },
    {
      'id': 'pomo_50',
      'title': 'بومودورو عميق 50 / 10',
      'badge': 'تركيز عميق',
      'study': 50,
      'break': 10,
      'desc': '50 دقيقة دراسة عميقة لمسائل الرياضيات والفيزياء والكيمياء + 10 دقائق استراحة.',
      'steps': [
        'مثالي لحل المسائل الوزارية الطويلة والملازم المركزة.',
        'استمر 50 دقيقة متواصلة دون تشتت.',
        'استرح 10 دقائق لتحافظ على كفاءة الاستيعاب.',
      ],
    },
    {
      'id': 'balanced_45',
      'title': 'جلسة 45 / 15',
      'badge': 'متوازن',
      'study': 45,
      'break': 15,
      'desc': '45 دقيقة دراسة متواصلة مع 15 دقيقة استراحة كافية لتناول وجبة خفيفة.',
      'steps': [
        'قسّم الفصل إلى وحدتين وأنجز وحدة في كل جلسة.',
        'استغل الـ 15 دقيقة في الحركة وتجديد الهواء.',
      ],
    },
    {
      'id': 'active_recall',
      'title': 'الاسترجاع النشط (Active Recall)',
      'badge': 'حفظ وفهم',
      'study': 30,
      'break': 5,
      'desc': '30 دقيقة تعتمد على استدعاء المعلومة من الذاكرة بدل القراءة السلبية فقط.',
      'steps': [
        'اقرأ الصفحة ثم أغلق الملزمة واسأل نفسك: ماذا فهمت؟',
        'اكتب القوانين أو التعاليل غيباً ثم قارنها بالأصل.',
        'ركّز في المراجعة على الأخطاء التي نسيتها.',
      ],
    },
    {
      'id': 'feynman',
      'title': 'تقنية فاينمان (Feynman)',
      'badge': 'فهم عميق',
      'study': 20,
      'break': 5,
      'desc': '20 دقيقة تشرح فيها الفكرة بأبسط لغة ممكنة وكأنك تشرحها لطالب آخر.',
      'steps': [
        'اكتب عنوان المفهوم في ورقة بيضاء.',
        'اشرحه بصوتك أو كتابةً بأسلوب بسيط دون تعقيد.',
        'كل نقطة تتعثر فيها ارجع للملزمة وأغلق الفجوة فوراً.',
      ],
    },
    {
      'id': 'spaced',
      'title': 'التكرار المتباعد (Spaced Repetition)',
      'badge': 'تثبيت طويل',
      'study': 25,
      'break': 5,
      'desc': '25 دقيقة لمراجعة الملاحظات والبطاقات الصعبة على فترات متباعدة.',
      'steps': [
        'راجع ملاحظات اليوم بعد ساعة، ثم غداً، ثم بعد 3 أيام.',
        'ضع علامة على الملاحظات الصعبة لتتكرر أكثر.',
      ],
    },
    {
      'id': 'custom',
      'title': 'مؤقت مخصص (حسب رغبتك)',
      'badge': 'مرن',
      'study': 35,
      'break': 7,
      'desc': 'اختر عدد دقائق الدراسة والاستراحة التي تناسب مستواك وطاقتك الآن.',
      'steps': [
        'حدّد مدة التركيز ومدة الراحة من الأسفل.',
        'التزم بالمؤقت حتى نهايته لرفع انضباطك.',
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
    _hiddenRoomIds = _loadHiddenRoomIds();
    _loadAll();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!_soloRunning && _activeRoom == null) return;
      bool phaseDone = false;
      setState(() {
        _nowMs = DateTime.now().millisecondsSinceEpoch;
        if (_soloRunning) {
          if (_soloRemainingSec > 1) {
            _soloRemainingSec--;
          } else {
            _soloRemainingSec = 0;
            phaseDone = true;
          }
        }
      });
      if (phaseDone) _onSoloPhaseCompleted();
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

  int _currentStudyMinutes() {
    final m = _studyMethods[_selectedMethodIdx];
    return m['id'] == 'custom' ? _customStudyMins : (m['study'] as int);
  }

  int _currentBreakMinutes() {
    final m = _studyMethods[_selectedMethodIdx];
    return m['id'] == 'custom' ? _customBreakMins : (m['break'] as int);
  }

  void _selectStudyMethod(int idx) {
    setState(() {
      _selectedMethodIdx = idx;
      _soloRunning = false;
      _soloIsBreak = false;
      _soloRemainingSec = _currentStudyMinutes() * 60;
    });
  }

  void _resetSoloTimer() {
    setState(() {
      _soloRunning = false;
      _soloRemainingSec =
          (_soloIsBreak ? _currentBreakMinutes() : _currentStudyMinutes()) * 60;
    });
  }

  void _toggleSoloPhase() {
    setState(() {
      _soloRunning = false;
      _soloIsBreak = !_soloIsBreak;
      _soloRemainingSec =
          (_soloIsBreak ? _currentBreakMinutes() : _currentStudyMinutes()) * 60;
    });
  }

  void _onSoloPhaseCompleted() {
    if (!_soloIsBreak) {
      final minsDone = _currentStudyMinutes();
      _soloCompletedSessions++;
      _soloTotalMinutes += minsDone;
      _soloIsBreak = true;
      _soloRemainingSec = _currentBreakMinutes() * 60;
      _soloRunning = false;
      showAppToast(context,
          'أحسنت! أنهيت جلسة تركيز ($minsDone د) — حان وقت الاستراحة ☕');
      Future.microtask(() async {
        await StudyStreakService.recordActivity(minutes: minsDone);
        final b1 = await AchievementsService.incrementMetric('solo_sessions');
        final b2 = await AchievementsService.incrementMetric('study_minutes', delta: minsDone);
        final allNew = [...b1, ...b2];
        if (allNew.isNotEmpty && mounted) {
          await showAchievementCelebration(context, allNew.first);
        }
      });
    } else {
      _soloIsBreak = false;
      _soloRemainingSec = _currentStudyMinutes() * 60;
      _soloRunning = false;
      showAppToast(context, 'انتهت الاستراحة! مستعد لجلسة دراسة جديدة 🚀');
    }
  }

  String _formatMmSs(int totalSec) {
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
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
    } catch (_) { /* non-fatal fallback */ }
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
          // ─── التبديل الهادئ بين الدراسة الفردية والأونلاين ───
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _soloTab = true),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _soloTab ? c.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 17,
                            color: _soloTab ? Colors.white : c.muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'ادرس وحدك',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: _soloTab ? Colors.white : c.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _soloTab = false),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: !_soloTab ? c.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.groups_outlined,
                            size: 17,
                            color: !_soloTab ? Colors.white : c.muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'مع الأصدقاء',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: !_soloTab ? Colors.white : c.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_soloTab)
            ..._buildSoloStudyWidgets(c)
          else ...[
            // ─── بطاقة الملخص والإحصائيات ───
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'غرفة الدراسة أونلاين',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: c.text,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: myDisplayId));
                          showAppToast(context, 'تم نسخ معرفك: $myDisplayId');
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: c.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.copy_rounded, size: 13, color: c.primary),
                              const SizedBox(width: 5),
                              Text(
                                myDisplayId,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _StatPill(
                        label: 'الانتصارات',
                        value: '${_stats['wins'] ?? 0}',
                        colors: c,
                      ),
                      Container(width: 1, height: 26, color: c.border),
                      _StatPill(
                        label: 'دقائق الدراسة',
                        value: '${_stats['totalMinutes'] ?? 0} د',
                        colors: c,
                      ),
                      Container(width: 1, height: 26, color: c.border),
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
                child: SkeletonCard(lines: 4),
              )
            else ...[
              if (_activeRoom != null) ...[
                _buildActiveRoomCard(c, _activeRoom!, myCode),
                const SizedBox(height: 12),
              ],

              // ─── دعوات الغرف الواردة ───
              if (roomInvites.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.primarySoft.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.mail_outline_rounded,
                              size: 18, color: c.primary),
                          const SizedBox(width: 8),
                          Text(
                            'دعوات غرف الدراسة (${roomInvites.length})',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: c.text,
                            ),
                          ),
                        ],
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
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (inv['title'] ?? 'غرفة دراسة').toString(),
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
                                  child: const Text('دخول'),
                                ),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ─── أزرار البدء (عندما لا توجد غرفة نشطة) ───
              if (_activeRoom == null || _activeRoom!['status'] == 'finished') ...[
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: c.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 19, color: c.primary),
                            const SizedBox(width: 6),
                            Text(
                              'دراسة عشوائية 1v1',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: c.text,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'ابحث عن طالب آخر الآن للدراسة معاً — من يبقى أخيراً يفوز.',
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: _busy ? null : _startRandom1v1,
                          icon: const Icon(Icons.search_rounded, size: 18),
                          label: const Text('بحث عشوائي 1v1'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: c.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.groups_rounded, size: 19, color: c.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'غرفة مع الأصدقاء',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: c.text,
                                ),
                              ),
                            ),
                            StatusTag('${_selectedFriendCodes.length}/4',
                                tone: TagTone.primary),
                          ],
                        ),
                        const SizedBox(height: 10),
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
                            'أضف أصدقاءك بالأسفل أولاً ثم اختر حتى 4 أصدقاء.',
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          )
                        else ...[
                          Text(
                            'اختر الأصدقاء للدعوة:',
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
                                label: Text((f['name'] ?? '').toString()),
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
                            icon: const Icon(Icons.send_rounded, size: 17),
                            label: const Text('إنشاء الغرفة وإرسال الدعوات'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ─── إضافة صديق وطلبات الصداقة ───
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: c.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.person_add_alt_1_rounded,
                              size: 18, color: c.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'إضافة صديق',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: c.text,
                              ),
                            ),
                          ),
                          if (_friends.isNotEmpty)
                            Text(
                              '${_friends.length} أصدقاء',
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _friendIdCtrl,
                              decoration: const InputDecoration(
                                hintText: 'أدخل معرف الصديق (ID)…',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _busy ? null : _sendFriendRequest,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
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
                            title: Text((req['name'] ?? '').toString()),
                            subtitle: Text(code.toUpperCase(),
                                style: TextStyle(fontSize: 11, color: c.muted)),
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
                    ],
                  ),
                ),
              ),

              // ─── سجل الغرف السابقة ───
              if (_rooms.any((r) =>
                  r['status'] == 'finished' &&
                  !_hiddenRoomIds.contains((r['id'] ?? '').toString()))) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'سجل الغرف السابقة',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: c.text),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _clearAllFinishedRooms,
                      icon: Icon(Icons.delete_sweep_outlined,
                          size: 18, color: c.muted),
                      label: Text('مسح السجل',
                          style: TextStyle(fontSize: 12, color: c.muted)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ..._rooms
                    .where((r) =>
                        r['status'] == 'finished' &&
                        !_hiddenRoomIds.contains((r['id'] ?? '').toString()))
                    .take(12)
                    .map((r) {
                  final roomId = (r['id'] ?? '').toString();
                  final (winner, winnerCode) = _resolveWinner(r);
                  final wonByMe =
                      winnerCode.isNotEmpty && winnerCode.toLowerCase() == myCode;
                  final subtitleText = winner.isNotEmpty
                      ? (wonByMe
                          ? 'فزت في هذه الجلسة'
                          : 'الفائز: $winner')
                      : 'انتهت الجلسة';
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: c.border),
                    ),
                    child: ListTile(
                      onTap: () => setState(() => _activeRoom = r),
                      leading: Icon(
                        wonByMe
                            ? Icons.emoji_events_rounded
                            : Icons.history_rounded,
                        color: wonByMe ? c.gold : c.primary,
                      ),
                      title: Text((r['title'] ?? 'غرفة دراسة').toString(),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13.5)),
                      subtitle: Text(subtitleText,
                          style: TextStyle(fontSize: 12, color: c.muted)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusTag(
                            wonByMe
                                ? 'فزت'
                                : (winner.isNotEmpty ? 'خسرت' : 'منتهية'),
                            tone: wonByMe ? TagTone.green : TagTone.neutral,
                          ),
                          if (roomId.isNotEmpty)
                            IconButton(
                              tooltip: 'حذف الجلسة',
                              icon: Icon(Icons.delete_outline_rounded,
                                  size: 19, color: c.muted),
                              onPressed: () => _hideFinishedRoom(roomId),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ],
        ],
      ),
    );
  }

  List<Widget> _buildSoloStudyWidgets(AppThemeColors c) {
    final method = _studyMethods[_selectedMethodIdx];
    final isCustom = method['id'] == 'custom';
    final totalPhaseSec =
        ((_soloIsBreak ? _currentBreakMinutes() : _currentStudyMinutes()) * 60)
            .clamp(1, 999999);
    final progress = (1 - (_soloRemainingSec / totalPhaseSec)).clamp(0.0, 1.0);
    final phaseColor = _soloIsBreak ? c.ok : c.primary;
    final steps = (method['steps'] as List).cast<String>();

    return [
      // ─── بطاقة المؤقت الرئيسية ───
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusTag(
                  _soloIsBreak ? 'وقت الاستراحة' : 'وقت التركيز',
                  tone: _soloIsBreak ? TagTone.green : TagTone.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    method['title'].toString(),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: c.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 170,
                height: 170,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 170,
                      height: 170,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        backgroundColor: c.border,
                        valueColor: AlwaysStoppedAnimation<Color>(phaseColor),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatMmSs(_soloRemainingSec),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            color: c.text,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _soloIsBreak
                              ? 'استراحة ${_currentBreakMinutes()} دقيقة'
                              : 'دراسة ${_currentStudyMinutes()} دقيقة',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => setState(() => _soloRunning = !_soloRunning),
                    icon: Icon(_soloRunning
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded),
                    label: Text(_soloRunning ? 'إيقاف مؤقت' : 'ابدأ الآن'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: phaseColor,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _resetSoloTimer,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Icon(Icons.refresh_rounded, size: 20),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _toggleSoloPhase,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _soloIsBreak ? 'للدراسة' : 'للاستراحة',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: c.border),
            const SizedBox(height: 10),
            Row(
              children: [
                _StatPill(
                  label: 'جلسات منجزة',
                  value: '$_soloCompletedSessions',
                  colors: c,
                ),
                Container(width: 1, height: 26, color: c.border),
                _StatPill(
                  label: 'دقائق فردية',
                  value: '$_soloTotalMinutes د',
                  colors: c,
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),

      // ─── اختيار المادة وفتح ملاحظاتها ───
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'المادة الحالية',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _soloSubject,
                      isDense: true,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: kSevenSubjects
                          .map((s) => DropdownMenuItem(
                                value: s,
                                child: Text(s,
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _soloSubject = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => Directionality(
                            textDirection: TextDirection.rtl,
                            child: Scaffold(
                              appBar: AppBar(
                                title: Text('ملاحظات $_soloSubject'),
                              ),
                              body: SubjectNotesScreen(
                                  initialSubject: _soloSubject),
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
                    label: const Text('ملاحظاتها'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),

      // ─── اختيار طريقة الدراسة بشكل مبسط ───
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'طريقة الدراسة',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: c.text,
                      ),
                    ),
                  ),
                  Text(
                    '${_currentStudyMinutes()}د / ${_currentBreakMinutes()}د',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(_studyMethods.length, (i) {
                    final m = _studyMethods[i];
                    final active = i == _selectedMethodIdx;
                    return Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: InkWell(
                        onTap: () => _selectStudyMethod(i),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: active ? c.primarySoft : c.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: active ? c.primary : c.border,
                            ),
                          ),
                          child: Text(
                            m['title'].toString(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: active ? c.primary : c.text,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                method['desc'].toString(),
                style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.45),
              ),
              if (isCustom) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text('الدراسة: $_customStudyMins د',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: c.text)),
                          Expanded(
                            child: Slider(
                              min: 10,
                              max: 120,
                              divisions: 22,
                              value: _customStudyMins.toDouble(),
                              onChanged: (v) {
                                setState(() {
                                  _customStudyMins = v.round();
                                  if (!_soloRunning && !_soloIsBreak) {
                                    _soloRemainingSec = _customStudyMins * 60;
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Text('الاستراحة: $_customBreakMins د',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: c.text)),
                          Expanded(
                            child: Slider(
                              min: 3,
                              max: 30,
                              divisions: 27,
                              value: _customBreakMins.toDouble(),
                              onChanged: (v) {
                                setState(() {
                                  _customBreakMins = v.round();
                                  if (!_soloRunning && _soloIsBreak) {
                                    _soloRemainingSec = _customBreakMins * 60;
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              InkWell(
                onTap: () => setState(() => _showMethodSteps = !_showMethodSteps),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        _showMethodSteps
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: c.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _showMethodSteps
                            ? 'إخفاء خطوات التطبيق'
                            : 'عرض خطوات التطبيق',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showMethodSteps) ...[
                const SizedBox(height: 6),
                ...steps.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              size: 15, color: c.ok),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s,
                              style: TextStyle(
                                  fontSize: 12.5, height: 1.4, color: c.text),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ],
          ),
        ),
      ),
    ];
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
    final (winnerName, resolvedWinnerCode) = _resolveWinner(room);
    final wonByMe =
        resolvedWinnerCode.isNotEmpty && resolvedWinnerCode.toLowerCase() == myCode;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusTag(
                  status == 'active'
                      ? 'قيد الدراسة'
                      : (status == 'waiting' ? 'بانتظار الدخول' : 'انتهت'),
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
                borderRadius: BorderRadius.circular(14),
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
                                    ? 'مبروك، أنت الفائز!'
                                    : 'الفائز: $winnerName')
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
                      fontSize: 36,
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
                'active' => 'يدرس الآن',
                'invited' => 'بانتظار الموافقة',
                'rejected' => 'رفض الدعوة',
                'left' => 'غادر الغرفة',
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
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: colors.primary),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: colors.muted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
