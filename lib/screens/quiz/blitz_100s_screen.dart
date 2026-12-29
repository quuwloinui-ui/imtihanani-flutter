import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/status_tag.dart';

class Blitz100sScreen extends StatefulWidget {
  const Blitz100sScreen({super.key});

  @override
  State<Blitz100sScreen> createState() => _Blitz100sScreenState();
}

class _Blitz100sScreenState extends State<Blitz100sScreen> {
  String _selectedSubject = 'شامل وزاري';
  String? _sessionId;
  Map<String, dynamic>? _question;
  int _score = 0;
  int _streak = 0;
  int _timeLeftMs = 100000;
  bool _finished = false;
  bool _busy = false;
  Timer? _timer;
  List<Map<String, dynamic>> _leaderboard = const [];
  final _writtenCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.dispose();
    _writtenCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLeaderboard() async {
    try {
      final res = await QuizRepository.instance.blitzLeaderboard();
      if (!mounted) return;
      setState(() {
        _leaderboard =
            (res['leaderboard'] as List?)
                ?.whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList() ??
            const [];
      });
    } catch (error, stack) {
      AppLog.error('blitz_100s_screen', error, stack);
    }
  }

  final _clock = ValueNotifier<int>(100000);
  final _elapsed = Stopwatch();
  void _startTicker() {
    _clock.value = _timeLeftMs;
    _elapsed
      ..reset()
      ..start();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || _finished) return;
      _timeLeftMs = (_timeLeftMs - _elapsed.elapsedMilliseconds).clamp(
        0,
        100000,
      );
      _elapsed.reset();
      _clock.value = _timeLeftMs;
      if (_timeLeftMs == 0) {
        setState(() => _finished = true);
        _timer?.cancel();
        _loadLeaderboard();
      }
    });
  }

  Future<void> _startBlitz() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.startBlitz(
        subject: _selectedSubject,
      );
      if (!mounted) return;
      setState(() {
        _sessionId = res['sessionId']?.toString();
        _question = res['question'] as Map<String, dynamic>?;
        _score = 0;
        _streak = 0;
        _timeLeftMs = (res['timeLeftMs'] as num?)?.toInt() ?? 100000;
        _finished = false;
        _busy = false;
      });
      _startTicker();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _answer(dynamic ans) async {
    final sid = _sessionId;
    final q = _question;
    if (sid == null || q == null || _busy || _finished) return;
    if (ans is String && ans.trim().isEmpty) {
      showAppToast(context, 'اكتب إجابتك أولاً');
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.answerBlitz(
        sid,
        q['id'].toString(),
        ans,
      );
      if (!mounted) return;
      _writtenCtrl.clear();
      final fin = _finished || res['finished'] == true;
      setState(() {
        _score = (res['score'] as num?)?.toInt() ?? _score;
        _streak = (res['streak'] as num?)?.toInt() ?? 0;
        _elapsed.reset();
        _timeLeftMs = ((res['timeLeftMs'] as num?)?.toInt() ?? _timeLeftMs)
            .clamp(0, _timeLeftMs);
        _clock.value = _timeLeftMs;
        _finished = fin;
        _question = res['nextQuestion'] as Map<String, dynamic>?;
        _busy = false;
      });
      if (fin) {
        _timer?.cancel();
        unawaited(_loadLeaderboard());
      } else {
        final delta = (res['deltaPoints'] as num?)?.toInt() ?? 0;
        showAppToast(
          context,
          delta > 0 ? '+5 نقاط!' : '-5 نقاط!',
          isError: delta < 0,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watch<ThemeProvider>().colors(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.bg,
          elevation: 0,
          title: Text(
            'تحدي الـ 100 ثانية',
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          iconTheme: IconThemeData(color: colors.text),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (_sessionId == null || _finished) ...[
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
                    Text(
                      _finished
                          ? 'انتهى الوقت! نتيجتك: $_score نقطة'
                          : 'اختبر تركيزك خلال 100 ثانية',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الوقت ثابت • 5 نقاط للصحيح وخصم 5 للخطأ',
                      style: TextStyle(color: colors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedSubject,
                      decoration: const InputDecoration(labelText: 'المادة'),
                      items:
                          const [
                                'شامل وزاري',
                                'الفيزياء',
                                'الكيمياء',
                                'الأحياء',
                                'الرياضيات',
                              ]
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedSubject = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _busy ? null : _startBlitz,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      icon: const Icon(Icons.flash_on_rounded),
                      label: Text(
                        _finished ? 'جولة جديدة' : 'ابدأ الـ 100 ثانية',
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.primary),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ValueListenableBuilder<int>(
                      valueListenable: _clock,
                      builder: (context, ms, child) => Text(
                        '⏱️ ${(ms / 1000).toStringAsFixed(1)} ث',
                        style: TextStyle(
                          color: ms < 15000 ? colors.danger : colors.primary,
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                        ),
                      ),
                    ),
                    Text(
                      'النقاط: $_score',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '$_streak متتالية',
                      style: TextStyle(
                        color: colors.warning,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_question != null) _buildQuestion(colors, _question!),
            ],
            if (_leaderboard.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'أرقام العراق القياسية (100 ثانية)',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._leaderboard
                        .take(10)
                        .map(
                          (r) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${r['name']} (${r['prov']})',
                                    style: TextStyle(
                                      color: colors.text,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${r['score']} ن · سلسلة ${r['maxStreak']}',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuestion(AppThemeColors colors, Map<String, dynamic> q) {
    final type = (q['type'] ?? 'mcq').toString();
    final opts =
        (q['opts'] as List?)?.map((e) => e.toString()).toList() ?? const [];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (q['t'] ?? '').toString(),
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 10),
          if (type == 'written' || type == 'fill') ...[
            TextField(
              controller: _writtenCtrl,
              decoration: const InputDecoration(
                hintText: 'اكتب الجواب بسرعة...',
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _busy ? null : () => _answer(_writtenCtrl.text.trim()),
              child: const Text('إرسال'),
            ),
          ] else
            ...List.generate(opts.length, (i) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ElevatedButton(
                  onPressed: _busy ? null : () => _answer(i),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  child: Text(opts[i]),
                ),
              );
            }),
        ],
      ),
    );
  }
}
