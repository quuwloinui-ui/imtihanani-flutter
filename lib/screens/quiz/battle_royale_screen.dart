import '../../core/utils/page_activity.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/status_tag.dart';

class BattleRoyaleScreen extends StatefulWidget {
  const BattleRoyaleScreen({super.key});

  @override
  State<BattleRoyaleScreen> createState() => _BattleRoyaleScreenState();
}

class _BattleRoyaleScreenState extends State<BattleRoyaleScreen> {
  Map<String, dynamic>? _room;
  bool _loading = true;
  bool _joining = false;
  bool _answering = false;
  String? _error;
  int? _selectedOption;
  Map<String, dynamic>? _lastFeedback;
  int _lastFeedbackRound = -1;
  Timer? _pollTimer;
  Timer? _tickTimer;
  final _lobbyTick = ValueNotifier<int>(0);
  int _nowMs = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _loadActive();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _pollStatus(),
    );
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          _room != null &&
          _room?['status'] != 'finished' &&
          pageInForeground(context)) {
        final now = context.read<AuthProvider>().nowMs();
        if (_room?['status'] == 'lobby') {
          _nowMs = now;
          // Only the time pill changes while waiting for a round.
          final start = (_room?['startsAt'] as num?)?.toInt() ?? 0;
          _lobbyTick.value = (start - now).clamp(0, start.abs());
        } else {
          setState(() => _nowMs = now);
        }
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _tickTimer?.cancel();
    _lobbyTick.dispose();
    super.dispose();
  }

  Future<void> _loadActive() async {
    if (_joining || _answering) return;
    final before = _room;
    try {
      final res = await QuizRepository.instance.activeRoyale();
      if (!mounted || !identical(before, _room) || _joining || _answering) {
        return;
      }
      final r = res['room'] as Map<String, dynamic>?;
      setState(() {
        _room = r;
        _nowMs = context.read<AuthProvider>().nowMs();
        _selectedOption = null;
        _lastFeedback = null;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || !identical(before, _room) || _joining || _answering) {
        return;
      }
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  bool _polling = false, _delayed = false;
  Future<void> _pollStatus() async {
    if (!mounted ||
        _polling ||
        _answering ||
        _joining ||
        !pageInForeground(context) ||
        _room?['status'] == 'finished') {
      return;
    }
    final id = _room?['id']?.toString();
    if (id == null || id.isEmpty) return;
    try {
      _polling = true;
      final before = _room;
      final res = await QuizRepository.instance.royaleStatus(id);
      if (!identical(before, _room) || _answering || _joining) return;
      _delayed = false;
      if (!mounted) return;
      final next = res['room'] as Map<String, dynamic>?;
      if (next == null) return;
      final prevRound = _room?['roundIndex'];
      final nextRound = next['roundIndex'];
      setState(() {
        _room = next;
        if (prevRound != nextRound) {
          _selectedOption = null;
          _lastFeedback = null;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _delayed = true);
    } finally {
      _polling = false;
    }
  }

  Future<void> _join() async {
    final id = _room?['id']?.toString();
    if (id == null || _joining) return;
    setState(() => _joining = true);
    try {
      final prov = context.read<AuthProvider>().user?.prov ?? '';
      final res = await QuizRepository.instance.joinRoyale(id, prov: prov);
      if (!mounted) return;
      setState(() {
        _room = res['room'] as Map<String, dynamic>? ?? _room;
        _joining = false;
      });
      if (res['spectator'] == true) {
        showAppToast(context, 'المعركة قيد التشغيل — تتابع الآن كمشاهد 👀');
      } else {
        showAppToast(context, 'تم حجز مقعدك في قاعة الباتل رويال! 🔥');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _joining = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _submitAnswer(int idx) async {
    final room = _room;
    if (room == null || _answering) return;
    final roomId = room['id']?.toString() ?? '';
    final roundIndex = (room['roundIndex'] as num?)?.toInt() ?? 0;
    setState(() {
      _answering = true;
      _selectedOption = idx;
    });
    try {
      final res = await QuizRepository.instance.answerRoyale(
        roomId,
        roundIndex,
        idx,
      );
      if (!mounted) return;
      setState(() {
        _answering = false;
        _lastFeedback = res;
        _lastFeedbackRound = roundIndex;
        if (res['room'] is Map<String, dynamic>) {
          _room = res['room'] as Map<String, dynamic>;
          if (_room?['roundIndex'] != roundIndex) _selectedOption = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _answering = false;
        _selectedOption = null;
      });
      showAppToast(context, e.toString(), isError: true);
    }
  }

  bool get _isManager =>
      AppConstants.isManager(context.read<AuthProvider>().user?.role ?? '');

  Future<void> _openRoomForStudents() async {
    final id = _room?['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final res = await QuizRepository.instance.openRoyaleRoom(id);
      if (!mounted) return;
      setState(() => _room = res['room'] as Map<String, dynamic>? ?? _room);
      showAppToast(context, 'تم فتح البطولة للطلاب وإرسال الإشعار! 🔓');
    } catch (e) {
      if (!mounted) return;
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _startBattleNow() async {
    final id = _room?['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final res = await QuizRepository.instance.startRoyaleNow(id);
      if (!mounted) return;
      setState(() => _room = res['room'] as Map<String, dynamic>? ?? _room);
      showAppToast(context, 'بدأت المعركة والتصفيات الآن! 🚀');
    } catch (e) {
      if (!mounted) return;
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openManagerSetup() async {
    final titleCtrl = TextEditingController(text: 'بطولة الباتل رويال الكبرى');
    final capacities = [10, 20, 50, 100, 200, 400, 500];
    int selectedCap = 400;
    String selectedSubj = 'شامل وزاري';
    String selectedChapter = 'كل الفصول';
    final chapters = [
      'كل الفصول',
      'الفصل الأول',
      'الفصل الثاني',
      'الفصل الثالث',
      'الفصل الرابع',
      'الفصل الخامس',
      'الفصل السادس',
      'الفصل السابع',
      'الفصل الثامن',
    ];
    final subjects = [
      'شامل وزاري',
      'الفيزياء',
      'الكيمياء',
      'الأحياء',
      'الرياضيات',
    ];
    List<dynamic> bankQs = [];
    final pickedIds = <String>{};
    bool loadingQs = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('⚙️ تجهيز البطولة (للمدير فقط)'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسم البطولة',
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'السعة القصوى (تصفيات):',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: capacities
                          .map(
                            (c) => ChoiceChip(
                              label: Text('$c'),
                              selected: selectedCap == c,
                              onSelected: (_) => setS(() => selectedCap = c),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedSubj,
                      decoration: const InputDecoration(labelText: 'المادة'),
                      items: subjects
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setS(() => selectedSubj = v ?? 'شامل وزاري'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: selectedChapter,
                      decoration: const InputDecoration(
                        labelText: 'الفصل الدراسي للامتحان',
                      ),
                      items: chapters
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setS(() => selectedChapter = v ?? 'كل الفصول'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.quiz_outlined),
                      label: Text(
                        loadingQs
                            ? 'جاري التحميل...'
                            : 'اختيار الأسئلة من البنك (${pickedIds.length} محدد)',
                      ),
                      onPressed: () async {
                        setS(() => loadingQs = true);
                        try {
                          final res = await QuizRepository.instance
                              .royaleBankQuestions(
                                subject: selectedSubj,
                                chapter: selectedChapter,
                              );
                          setS(() {
                            bankQs = (res['questions'] as List?) ?? [];
                            loadingQs = false;
                          });
                        } catch (_) {
                          setS(() => loadingQs = false);
                        }
                      },
                    ),
                    if (bankQs.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 160),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: bankQs.length,
                          itemBuilder: (_, i) {
                            final q = bankQs[i] as Map<String, dynamic>;
                            final qid = q['id'].toString();
                            return CheckboxListTile(
                              dense: true,
                              value: pickedIds.contains(qid),
                              title: Text(
                                q['t']?.toString() ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              subtitle: Text(
                                '${q['ch'] ?? ''}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              onChanged: (v) => setS(() {
                                if (v == true) {
                                  pickedIds.add(qid);
                                } else {
                                  pickedIds.remove(qid);
                                }
                              }),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              OutlinedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _submitCreateRoyale(
                    title: titleCtrl.text.trim(),
                    subject: selectedSubj,
                    chapter: selectedChapter,
                    maxPlayers: selectedCap,
                    questionIds: pickedIds.toList(),
                    openNow: false,
                  );
                },
                child: const Text('حفظ (مقفول للطلاب)'),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _submitCreateRoyale(
                    title: titleCtrl.text.trim(),
                    subject: selectedSubj,
                    chapter: selectedChapter,
                    maxPlayers: selectedCap,
                    questionIds: pickedIds.toList(),
                    openNow: true,
                  );
                },
                child: const Text('تجهيز وفتح للطلاب 🔓'),
              ),
            ],
          ),
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 400), titleCtrl.dispose);
  }

  Future<void> _submitCreateRoyale({
    required String title,
    required String subject,
    required String chapter,
    required int maxPlayers,
    required List<String> questionIds,
    required bool openNow,
  }) async {
    try {
      final res = await QuizRepository.instance.createRoyaleRoom({
        'title': title.isEmpty ? 'بطولة الباتل رويال' : title,
        'subject': subject,
        'chapter': chapter,
        'maxPlayers': maxPlayers,
        if (questionIds.length >= 2) 'questionIds': questionIds,
        'openNow': openNow,
      });
      if (!mounted) return;
      setState(() => _room = res['room'] as Map<String, dynamic>? ?? _room);
      showAppToast(
        context,
        openNow
            ? 'تم تجهيز البطولة وفتحها للطلاب ($maxPlayers مقعد) 🔓'
            : 'تم حفظ البطولة وهي مقفولة حتى تفتحها للطلاب 🔒',
      );
    } catch (e) {
      if (!mounted) return;
      showAppToast(context, e.toString(), isError: true);
    }
  }

  String _formatRemaining(int targetMs) {
    final diffSec = ((targetMs - _nowMs) / 1000).ceil();
    if (diffSec <= 0) return '00:00';
    final h = diffSec ~/ 3600;
    final m = (diffSec % 3600) ~/ 60;
    final s = diffSec % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watch<ThemeProvider>().colors(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.surface,
          elevation: 0,
          title: Text(
            'الباتل رويال الوزاري',
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          iconTheme: IconThemeData(color: colors.text),
          actions: [
            IconButton(
              icon: Icon(
                _isManager
                    ? Icons.admin_panel_settings_rounded
                    : Icons.lock_rounded,
              ),
              tooltip: _isManager
                  ? 'تجهيز وإدارة البطولة'
                  : 'مقفول للمدير والقائد فقط',
              onPressed: _isManager
                  ? _openManagerSetup
                  : () => showAppToast(
                      context,
                      'أيقونة إنشاء البطولة مقفولة للمدير فقط 🔒',
                    ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadActive,
              tooltip: 'تحديث القاعة',
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _room == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 42,
                        color: colors.muted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.muted),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadActive,
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              )
            : _room == null && !_isManager
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('لا توجد معركة متاحة الآن'),
                    TextButton.icon(
                      onPressed: _loadActive,
                      icon: const Icon(Icons.refresh),
                      label: const Text('تحديث'),
                    ),
                  ],
                ),
              )
            : _buildBody(colors),
      ),
    );
  }

  Widget _buildBody(AppThemeColors colors) {
    final room = _room ?? {};
    final status = (room['status'] ?? 'lobby').toString();
    final playerCount = (room['playerCount'] as num?)?.toInt() ?? 0;
    final aliveCount = (room['aliveCount'] as num?)?.toInt() ?? 0;
    final maxPlayers = (room['maxPlayers'] as num?)?.toInt() ?? 100;
    final joined = room['joined'] == true;
    final alive = room['alive'] == true;
    final score = (room['score'] as num?)?.toInt() ?? 0;
    final roundIndex = (room['roundIndex'] as num?)?.toInt() ?? 0;
    final totalRounds = (room['totalRounds'] as num?)?.toInt() ?? 6;
    final startsAt = (room['startsAt'] as num?)?.toInt() ?? 0;
    final roundEndsAt = (room['roundEndsAt'] as num?)?.toInt() ?? 0;
    final topGovs =
        (room['topGovernorates'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const [];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // بطاقة الحالة العليا
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: status == 'live'
                          ? colors.danger.withValues(alpha: 0.14)
                          : status == 'finished'
                          ? colors.success.withValues(alpha: 0.14)
                          : colors.primarySoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      status == 'live'
                          ? 'مباشر الآن · الجولة ${roundIndex + 1}/$totalRounds'
                          : status == 'finished'
                          ? 'انتهت المعركة'
                          : 'غرفة الانتظار',
                      style: TextStyle(
                        color: status == 'live'
                            ? colors.danger
                            : status == 'finished'
                            ? colors.success
                            : colors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    status == 'live'
                        ? 'الناجون: $aliveCount / $playerCount'
                        : 'المقعد: $playerCount / $maxPlayers',
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                (room['title'] ?? 'الباتل رويال الوزاري').toString(),
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${room['subject'] ?? 'شامل وزاري'} · ${room['chapter'] ?? 'كل الفصول'}',
                style: TextStyle(color: colors.muted, fontSize: 13),
              ),
              if ((room['stageLabel'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  room['stageLabel'].toString(),
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
              if (status == 'draft') ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock_rounded, color: Colors.amber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _isManager
                              ? 'البطولة مقفولة الآن أثناء التجهيز — اضغط فتح للطلاب عند الجاهزية'
                              : 'البطولة مقفولة حالياً حتى يكمل المدير تجهيز الفصل والأسئلة ويفتحها للطلاب',
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isManager) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const Text('فتح البطولة للطلاب الآن 🔓'),
                      onPressed: _openRoomForStudents,
                    ),
                  ),
                ],
              ] else if (status == 'lobby' && _isManager) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.danger,
                    ),
                    icon: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'بدء المعركة والتصفيات الآن 🚀',
                      style: TextStyle(color: Colors.white),
                    ),
                    onPressed: _startBattleNow,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  if (status == 'lobby')
                    ValueListenableBuilder<int>(
                      valueListenable: _lobbyTick,
                      builder: (_, tick, child) => _statPill(
                        colors,
                        'البدء خلال',
                        _formatRemaining(startsAt),
                      ),
                    )
                  else
                    _statPill(
                      colors,
                      status == 'live' ? 'وقت الجولة' : 'البدء خلال',
                      _formatRemaining(
                        status == 'live' ? roundEndsAt : startsAt,
                      ),
                    ),
                  const SizedBox(width: 10),
                  _statPill(colors, 'نقاطك', '$score'),
                  const SizedBox(width: 10),
                  _statPill(
                    colors,
                    'وضعك',
                    !joined
                        ? 'لم تنضم'
                        : alive
                        ? 'ناجٍ 🔥'
                        : 'مشاهد 👀',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (status == 'lobby')
          _buildLobbyCard(colors, joined, playerCount, maxPlayers),
        if (_delayed)
          const Text('الاتصال ضعيف • نحاول استعادة التزامن تلقائياً'),
        if (status == 'live') ...[
          LinearProgressIndicator(
            value:
                ((roundEndsAt - _nowMs) /
                        (((room['roundSecs'] ?? 20) as num) * 1000))
                    .clamp(0.0, 1.0)
                    .toDouble(),
          ),
          const SizedBox(height: 8),
          if (_nowMs >= roundEndsAt && room['nextPreview'] != null)
            _buildLiveQuestionCard(
              colors,
              {
                ...room,
                'question': room['nextPreview'],
                'answeredCurrentRound': true,
              },
              joined,
              alive,
              roundIndex + 1,
            )
          else
            _buildLiveQuestionCard(colors, room, joined, alive, roundIndex),
          if (_nowMs >= roundEndsAt)
            const Text('بانتظار تأكيد الجولة من الخادم…'),
        ],
        if (status == 'finished') _buildFinishedCard(colors, room),

        if (topGovs.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildGovernorateWarCard(colors, topGovs),
        ],
      ],
    );
  }

  Widget _statPill(AppThemeColors colors, String label, String value) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: colors.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            children: [
              Text(label, style: TextStyle(color: colors.muted, fontSize: 11)),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildLobbyCard(
    AppThemeColors colors,
    bool joined,
    int playerCount,
    int maxPlayers,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Icon(Icons.groups_rounded, size: 42, color: colors.primary),
          const SizedBox(height: 10),
          Text(
            joined
                ? 'أنت جاهز في قاعة الانتظار!'
                : 'احجز مقعدك في معركة الـ $maxPlayers طالب',
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'كل جولة لها وقت محدد. الإجابة الخاطئة تقصيك فوراً من المنافسة وتنقلك لوضع المشاهدة مع شرح الفخ الوزاري.',
            style: TextStyle(color: colors.muted, fontSize: 12.5, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: joined || _joining ? null : _join,
            icon: Icon(
              joined ? Icons.check_circle_outline_rounded : Icons.bolt_rounded,
            ),
            label: Text(
              _joining
                  ? 'جاري الحجز...'
                  : joined
                  ? 'تم حجز المقعد ($playerCount/$maxPlayers)'
                  : 'انضم للمعركة الآن',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveQuestionCard(
    AppThemeColors colors,
    Map<String, dynamic> room,
    bool joined,
    bool alive,
    int roundIndex,
  ) {
    final q = room['question'] as Map<String, dynamic>?;
    if (q == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.border),
        ),
        child: Center(
          child: Text(
            'جاري تحضير سؤال الجولة...',
            style: TextStyle(color: colors.muted),
          ),
        ),
      );
    }

    final opts =
        (q['opts'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    final answered =
        room['answeredCurrentRound'] == true ||
        _lastFeedbackRound == roundIndex;
    final fb = _lastFeedbackRound == roundIndex ? _lastFeedback : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((q['subject'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${q['subject']} · ${q['ch'] ?? ''}',
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          Text(
            (q['t'] ?? '').toString(),
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          ...List.generate(opts.length, (i) {
            final isPicked = _selectedOption == i;
            final isCorrectOpt = fb != null && fb['correctAns'] == i;
            Color borderCol = colors.border;
            Color bgCol = colors.bg;
            if (fb != null) {
              if (isCorrectOpt) {
                borderCol = colors.success;
                bgCol = colors.success.withValues(alpha: 0.12);
              } else if (isPicked && fb['correct'] == false) {
                borderCol = colors.danger;
                bgCol = colors.danger.withValues(alpha: 0.12);
              }
            } else if (isPicked) {
              borderCol = colors.primary;
              bgCol = colors.primarySoft;
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap:
                    (!joined ||
                        !alive ||
                        answered ||
                        _answering ||
                        _nowMs >= (room['roundEndsAt'] ?? 0))
                    ? null
                    : () => _submitAnswer(i),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: bgCol,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderCol, width: 1.3),
                  ),
                  child: Text(
                    opts[i],
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            );
          }),
          if (fb != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: fb['correct'] == true
                    ? colors.success.withValues(alpha: 0.12)
                    : colors.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (fb['message'] ?? '').toString(),
                    style: TextStyle(
                      color: fb['correct'] == true
                          ? colors.success
                          : colors.danger,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  if ((fb['exp'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      fb['exp'].toString(),
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else if (!joined) ...[
            const SizedBox(height: 4),
            Text(
              'المعركة جارية — تتابع الآن بوضع المشاهدة.',
              style: TextStyle(color: colors.muted, fontSize: 12.5),
            ),
          ] else if (!alive) ...[
            const SizedBox(height: 4),
            Text(
              'تم إقصاؤك — تتابع الآن صمود بقية المحافظات كمشاهد 👀',
              style: TextStyle(
                color: colors.danger,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFinishedCard(AppThemeColors colors, Map<String, dynamic> room) {
    final winners =
        (room['winners'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const [];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events_rounded, color: colors.warning, size: 26),
              const SizedBox(width: 8),
              Text(
                'منصة أبطال المعركة',
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (winners.isEmpty)
            Text('انتهت المعركة.', style: TextStyle(color: colors.muted))
          else
            ...winners.asMap().entries.map((e) {
              final i = e.key;
              final w = e.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '#${i + 1}',
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (w['name'] ?? '').toString(),
                              style: TextStyle(
                                color: colors.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${w['prov'] ?? 'العراق'}${(w['dream'] ?? '').toString().isNotEmpty ? ' · حلم: ${w['dream']}' : ''}',
                              style: TextStyle(
                                color: colors.muted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${w['score'] ?? 0} نقطة',
                        style: TextStyle(
                          color: colors.success,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildGovernorateWarCard(
    AppThemeColors colors,
    List<Map<String, dynamic>> topGovs,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'حرب المحافظات المباشرة',
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...topGovs.asMap().entries.map((entry) {
            final idx = entry.key;
            final g = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${idx + 1}.',
                      style: TextStyle(
                        color: colors.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      (g['prov'] ?? 'العراق').toString(),
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  Text(
                    'ناجون: ${g['survivors'] ?? 0}',
                    style: TextStyle(color: colors.muted, fontSize: 12),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${g['points'] ?? 0} ن',
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
