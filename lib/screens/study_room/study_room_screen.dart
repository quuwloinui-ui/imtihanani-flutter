import '../../core/utils/page_activity.dart';

import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:async';

import 'solo_clock.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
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

part 'study_room_actions.dart';
part 'study_room_lobby.dart';
part 'study_solo.dart';
part 'study_room_active.dart';
part 'study_room_stats.dart';

class StudyRoomScreen extends StatefulWidget {
  const StudyRoomScreen({super.key});

  @override
  State<StudyRoomScreen> createState() => StudyRoomState();
}

class StudyRoomState extends State<StudyRoomScreen> {
  final _friendIdCtrl = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  Timer? _tickTimer;
  Timer? _pollTimer;
  String _roomCursor = '';
  bool _paging = false, _polling = false;
  int _pollFailures = 0;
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
    } catch (error, stack) {
      AppLog.error('study_room_screen', error, stack);
    }
    return {};
  }

  Future<void> _hideFinishedRoom(String roomId) async {
    setState(() => _hiddenRoomIds.add(roomId));
    await PrefsStorage.setString(
      _hiddenRoomsKey,
      jsonEncode(_hiddenRoomIds.toList()),
    );
  }

  Future<void> _clearAllFinishedRooms() async {
    final ids = _rooms
        .where((r) => r['status'] == 'finished')
        .map((r) => (r['id'] ?? '').toString())
        .where((id) => id.isNotEmpty);
    setState(() => _hiddenRoomIds.addAll(ids));
    await PrefsStorage.setString(
      _hiddenRoomsKey,
      jsonEncode(_hiddenRoomIds.toList()),
    );
  }

  (String winnerName, String winnerCode) _resolveWinner(
    Map<String, dynamic> room,
  ) {
    var wName = (room['winnerName'] ?? '').toString().trim();
    var wCode = (room['winnerCode'] ?? '').toString().trim();
    return (wName, wCode);
  }

  // ─── وضع الدراسة الفردية (ادرس وحدك) ───
  bool _soloTab = true;
  bool _showMethodSteps = false;
  late final SoloClock _clock;
  int get _soloRemainingSec => _clock.remaining(_nowMs);
  bool _confirming = false;
  bool get _inRoom =>
      _activeRoom != null && _activeRoom!['status'] != 'finished';
  Future<bool> requestExit() async {
    if (_busy || _confirming) return false;
    if (!_inRoom) return true;
    _confirming = true;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('هل تريد الخروج؟ سوف تخسر'),
          content: Text(
            _activeRoom?['status'] == 'waiting'
                ? 'سيُلغى الانتظار. تُحتسب الخسارة إن بدأت الجولة.'
                : 'ستُسجّل خسارتك ولن تتمكن من العودة إلى هذه الجولة.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('البقاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد الخروج'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return false;
      if (!_inRoom) return true;
      return await _leaveActiveRoom();
    } finally {
      _confirming = false;
    }
  }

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
      'desc':
          '45 دقيقة دراسة متواصلة مع 15 دقيقة استراحة كافية لتناول وجبة خفيفة.',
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
      'desc':
          '20 دقيقة تشرح فيها الفكرة بأبسط لغة ممكنة وكأنك تشرحها لطالب آخر.',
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
      'desc':
          'اختر عدد دقائق الدراسة والاستراحة التي تناسب مستواك وطاقتك الآن.',
      'steps': [
        'حدّد مدة التركيز ومدة الراحة من الأسفل.',
        'التزم بالمؤقت حتى نهايته لرفع انضباطك.',
      ],
    },
  ];

  void _refresh(VoidCallback update) => setState(update);

  @override
  void initState() {
    super.initState();
    _clock = SoloClock.forStudent(
      context.read<AuthProvider>().user?.code.toLowerCase() ?? 'guest',
    );
    if (!kSevenSubjects.contains(_clock.subject)) {
      _clock.subject = kSevenSubjects.first;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tick();
    });
    _hiddenRoomIds = _loadHiddenRoomIds();
    _loadAll();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted || (!_clock.running && _activeRoom == null)) return;
    setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
    if (_clock.running && _soloRemainingSec == 0) _onSoloPhaseCompleted();
  }

  void _toggleRunning() {
    final wasRunning = _clock.running;
    _tick();
    if (wasRunning && !_clock.running) return;
    setState(() {
      _nowMs = DateTime.now().millisecondsSinceEpoch;
      _clock.toggle(_nowMs);
    });
    unawaited(_clock.save());
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _pollTimer?.cancel();
    _friendIdCtrl.dispose();
    super.dispose();
  }

  int _currentStudyMinutes() {
    final m = _studyMethods[_clock.method];
    return m['id'] == 'custom' ? _clock.customStudy : (m['study'] as int);
  }

  int _currentBreakMinutes() {
    final m = _studyMethods[_clock.method];
    return m['id'] == 'custom' ? _clock.customBreak : (m['break'] as int);
  }

  void _selectStudyMethod(int idx) {
    setState(() {
      _clock.method = idx;
      if (!_clock.underway) {
        _clock.reset(
          (_clock.resting ? _currentBreakMinutes() : _currentStudyMinutes()) *
              60,
        );
      }
    });
    unawaited(_clock.save());
    if (_clock.underway) {
      showAppToast(context, 'سيُطبَّق الوقت الجديد على الجلسة التالية');
    }
  }

  void _resetSoloTimer() {
    setState(
      () => _clock.reset(
        (_clock.resting ? _currentBreakMinutes() : _currentStudyMinutes()) * 60,
      ),
    );
    unawaited(_clock.save());
  }

  void _toggleSoloPhase() {
    _clock.resting = !_clock.resting;
    _resetSoloTimer();
  }

  void _onSoloPhaseCompleted() {
    if (!_clock.resting) {
      final minsDone = _clock.duration ~/ 60;
      _clock.sessions++;
      _clock.minutes += minsDone;
      _clock.resting = true;
      _resetSoloTimer();
      showAppToast(
        context,
        'أحسنت! أنهيت جلسة تركيز ($minsDone د) — حان وقت الاستراحة ☕',
      );
      Future.microtask(() async {
        await StudyStreakService.recordActivity(minutes: minsDone);
        final b1 = await AchievementsService.incrementMetric('solo_sessions');
        final b2 = await AchievementsService.incrementMetric(
          'study_minutes',
          delta: minsDone,
        );
        final allNew = [...b1, ...b2];
        if (allNew.isNotEmpty && mounted) {
          await showAchievementCelebration(context, allNew.first);
        }
      });
    } else {
      _clock.resting = false;
      _resetSoloTimer();
      showAppToast(context, 'انتهت الاستراحة! مستعد لجلسة دراسة جديدة 🚀');
    }
  }

  String _formatMmSs(int totalSec) {
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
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
  Widget build(BuildContext context) => _roomBody(context);
}
