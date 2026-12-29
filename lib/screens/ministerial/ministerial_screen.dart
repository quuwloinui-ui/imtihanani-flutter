import 'dart:async';
import 'dart:convert';

import '../../core/storage/mistake_notebook_service.dart';
import '../../core/storage/prefs_storage.dart';
import '../../core/utils/app_log.dart';

import 'package:material_ui/material_ui.dart';

import 'paper_generator.dart';

import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/ministerial_questions_2027.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../repositories/ai_repository.dart';
import '../../repositories/quiz_repository.dart';
import '../../services/ai_voice_service.dart';
import '../../widgets/status_tag.dart';

class MinisterialScreen extends StatefulWidget {
  const MinisterialScreen({super.key, this.initialSubject});
  final String? initialSubject;

  @override
  State<MinisterialScreen> createState() => _MinisterialScreenState();
}

class _MinisterialScreenState extends State<MinisterialScreen> {
  int _tabIndex = 0; // 0: الأسئلة الوزارية، 1: مولد ورقة الامتحان

  // ===== Tab 1: الأسئلة الوزارية (الأرشيف المدمج + بنك الأسئلة السحابي) =====
  String _subject = AppConstants.iraqi6thSubjects.first;
  String _chapter = 'الكل';
  String _topic = 'الكل';
  String _year = 'الكل';
  String _round = 'الكل';
  int _currentIndex = 0;
  final _favorites = <String>{};
  final _hard = <String>{};
  int _mode = 0;
  int _font = 18;
  late final String _storage = 'reader_${MistakeNotebookService.account}';
  String? _resume;
  final _anchor = GlobalKey();
  String _id(MinisterialQaItem q) {
    if (q.originalIndex != null) return 'm${q.originalIndex}';
    final s = jsonEncode([
      q.subject,
      q.year,
      q.round,
      q.chapter,
      q.topic,
      q.question,
    ]);
    int a = 0, b = 0;
    for (final u in s.codeUnits) {
      a = (a * 31 + u) & 0x7fffffff;
      b = (b * 131 + u) & 0x7fffffff;
    }
    return 'q$a-$b';
  }

  void _loadReading() {
    final raw = PrefsStorage.getString(_storage);
    if (raw.isNotEmpty && MistakeNotebookService.account != 'guest') {
      try {
        final state = jsonDecode(raw) as Map;
        _favorites.addAll(List<String>.from(state['stars']));
        _hard.addAll(List<String>.from(state['hard']));
        _font = (state['font'] as int).clamp(16, 26);
        if (widget.initialSubject == null &&
            AppConstants.iraqi6thSubjects.contains(state['subject'])) {
          _subject = state['subject'];
          _chapter = state['chapter'] as String;
          _topic = state['topic'] as String;
          if (kMinisterialYears.contains(state['year'])) _year = state['year'];
          if (kMinisterialRounds.contains(state['round'])) {
            _round = state['round'];
          }
          _resume = state['last'] as String?;
          _restoreAnchor();
        }
      } catch (e, st) {
        AppLog.error('reader.preferences', e, st);
      }
    }
    if (AppConstants.iraqi6thSubjects.contains(widget.initialSubject)) {
      _subject = widget.initialSubject!;
    }
  }

  void _restoreAnchor() {
    if (_resume == null) return;
    final i = _filteredQuestions.indexWhere((q) => _id(q) == _resume);
    if (i >= 0) {
      _currentIndex = i;
      _resume = null;
    }
  }

  void _remember() {
    if (MistakeNotebookService.account == 'guest') return;
    final rows = _filteredQuestions;
    unawaited(
      PrefsStorage.setString(
        _storage,
        jsonEncode({
          'stars': _favorites.toList(),
          'hard': _hard.toList(),
          'font': _font,
          'subject': _subject,
          'chapter': _chapter,
          'topic': _topic,
          'year': _year,
          'round': _round,
          'last': rows.isEmpty
              ? null
              : _id(rows[_currentIndex.clamp(0, rows.length - 1)]),
        }),
      ),
    );
  }

  void _mark(Set<String> set, MinisterialQaItem q, int mode) {
    setState(() {
      final id = _id(q);
      if (!set.add(id)) set.remove(id);
      if (_mode == mode) {
        _filterKey = null;
        _selectQuestion(_currentIndex);
      } else {
        _remember();
      }
    });
  }

  void _turn(int index) {
    setState(() => _selectQuestion(index));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _anchor.currentContext;
      if (mounted && ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
        );
      }
    });
  }

  final _pools = <String, List<MinisterialQaItem>>{};
  final _inFlight = <String>{};
  Object? _filterKey;
  List<MinisterialQaItem> _results = [];
  int _voiceSession = 0;
  void _selectQuestion(int index) {
    _resume = null;
    _currentIndex = index;
    _remember();
    ++_voiceSession;
    if (_reciting) unawaited(_voice.stopListening());
    _reciting = false;
    _checkingRecite = false;
    _showSolution = false;
    _reciteResult = null;
    _spokenText = '';
  }

  bool _showSolution = false;

  // كاش الأسئلة المرفوعة من لوحة الإدارة (/api/bank/qa) لكل مادة
  final Map<String, List<MinisterialQaItem>> _cloudCache = {};
  bool _loadingCloud = false;

  // التسميع الصوتي
  final AiVoiceService _voice = AiVoiceService();
  bool _reciting = false;
  bool _checkingRecite = false;
  String _spokenText = '';
  Map<String, dynamic>? _reciteResult;

  late final PaperSettings _paper;

  @override
  void initState() {
    super.initState();
    _loadReading();
    _paper = PaperSettings(_subject);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadCloudForSubject(_subject);
    });
  }

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  Future<void> _loadCloudForSubject(
    String subject, {
    bool force = false,
  }) async {
    final waiting = !isMinisterialQuestionsLoaded;
    await ensureMinisterialQuestionsLoaded();
    if (waiting && mounted && isMinisterialQuestionsLoaded) {
      setState(() {
        _pools.clear();
        _filterKey = null;
        _restoreAnchor();
      });
    }
    if (!mounted ||
        (!force && _cloudCache.containsKey(subject)) ||
        !_inFlight.add(subject)) {
      return;
    }
    if (mounted) setState(() => _loadingCloud = true);
    try {
      final res = await QuizRepository.instance.qaBank(
        subject: subject,
        paged: false,
        limit: 0,
      );
      final rawList = res['questions'];
      final parsed = <MinisterialQaItem>[];
      if (rawList is List) {
        for (final item in rawList) {
          if (item is! Map) continue;
          final qText = (item['t'] ?? '').toString().trim();
          if (qText.isEmpty) continue;
          String ansText = (item['modelAnswer'] ?? '').toString().trim();
          if (ansText.isEmpty && item['opts'] is List && item['ans'] is num) {
            final opts = item['opts'] as List;
            final idx = (item['ans'] as num).toInt();
            if (idx >= 0 && idx < opts.length) {
              ansText = opts[idx].toString().trim();
            }
          }
          if (ansText.isEmpty) {
            ansText = 'راجع الحل النموذجي في بنك الأسئلة.';
          }
          final ch = (item['chapter'] ?? '').toString().trim();
          final tp = (item['topic'] ?? '').toString().trim();
          final yrRaw = (item['year'] ?? '').toString().trim();
          final rdRaw = (item['round'] ?? '').toString().trim();

          final yrMatch = RegExp(r'20(?:1[5-9]|2[0-6])')
              .firstMatch('$yrRaw $ch $qText');
          final year = yrRaw.isNotEmpty
              ? yrRaw
              : (yrMatch?.group(0) ?? 'وزاري');

          String round = rdRaw;
          if (round.isEmpty) {
            final hay = '$ch $qText';
            if (hay.contains('تمهيدي')) {
              round = 'التمهيدي';
            } else if (hay.contains('الدور الثالث')) {
              round = 'الدور الثالث';
            } else if (hay.contains('الدور الثاني')) {
              round = 'الدور الثاني';
            } else {
              round = 'الدور الأول';
            }
          }

          parsed.add(
            MinisterialQaItem(
              subject: (item['subject'] ?? subject).toString().trim(),
              chapter: ch.isNotEmpty ? ch : 'بنك الأسئلة الوزاري',
              topic: tp.isNotEmpty ? tp : (ch.isNotEmpty ? ch : 'عام'),
              year: year,
              round: round,
              question: qText,
              answer: ansText,
            ),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        final old = subject == _subject
            ? _filteredQuestions.elementAtOrNull(_currentIndex)
            : null;
        _cloudCache[subject] = parsed;
        _pools.remove(subject);
        _filterKey = null;
        if (subject == _subject) {
          if (old != null && _resume == null) _resume = _id(old);
          _restoreAnchor();
          if (old != null &&
              old != _filteredQuestions.elementAtOrNull(_currentIndex)) {
            _selectQuestion(_currentIndex);
          }
        }
      });
    } catch (_) {
      if (force && mounted) {
        showAppToast(
          context,
          'تعذّر التحديث. يمكنك متابعة الأسئلة المحفوظة.',
          isError: true,
        );
      }
    } finally {
      _inFlight.remove(subject);
      if (mounted) setState(() => _loadingCloud = _inFlight.isNotEmpty);
    }
  }

  List<MinisterialQaItem> _poolFor(String subject) {
    return _pools.putIfAbsent(
      subject,
      () => [
        ...kMinisterialQuestions2027.where((q) => q.subject == subject),
        ...?_cloudCache[subject],
      ],
    );
  }

  List<String> get _chaptersForSubject {
    final set = <String>{};
    for (final q in _poolFor(_subject)) {
      set.add(q.chapter);
    }
    return ['الكل', ...set];
  }

  List<String> get _topicsForChapter {
    final set = <String>{};
    for (final q in _poolFor(_subject)) {
      if (_chapter == 'الكل' || q.chapter == _chapter) {
        set.add(q.topic);
      }
    }
    return ['الكل', ...set];
  }

  List<MinisterialQaItem> get _filteredQuestions {
    final key = (_subject, _chapter, _topic, _year, _round, _mode);
    if (_filterKey == key) return _results;
    _filterKey = key;
    return _results = _poolFor(_subject).where((q) {
      if (_chapter != 'الكل' && q.chapter != _chapter) return false;
      if (_topic != 'الكل' && q.topic != _topic) return false;
      if (!matchesMinisterialYear(q.year, _year)) return false;
      if (!matchesMinisterialRound(q.round, _round)) return false;
      if (_mode == 1 && !_favorites.contains(_id(q))) return false;
      if (_mode == 2 && !_hard.contains(_id(q))) return false;
      return true;
    }).toList();
  }

  Future<void> _toggleRecite(MinisterialQaItem item) async {
    final session = _voiceSession;
    if (_reciting) {
      await _voice.stopListening();
      if (!mounted || session != _voiceSession || !_reciting) return;
      setState(() => _reciting = false);
      if (_spokenText.trim().isNotEmpty) {
        await _gradeRecitation(item, _spokenText.trim());
      }
      return;
    }
    setState(() {
      _reciting = true;
      _spokenText = '';
      _reciteResult = null;
    });
    final ok = await _voice.startListening(
      onResult: (words, isFinal) {
        if (!mounted || !_reciting || session != _voiceSession) return;
        setState(() => _spokenText = words);
        if (isFinal) {
          setState(() => _reciting = false);
          if (words.trim().isNotEmpty) {
            _gradeRecitation(item, words.trim());
          }
        }
      },
    );
    if (!ok && mounted && session == _voiceSession) {
      setState(() => _reciting = false);
      showAppToast(
        context,
        'تعذر تفعيل الميكروفون للتسميع الصوتي',
        isError: true,
      );
    }
  }

  Future<void> _gradeRecitation(MinisterialQaItem item, String spoken) async {
    if (_checkingRecite) return;
    final session = _voiceSession;
    setState(() => _checkingRecite = true);
    try {
      final res = await AiRepository.instance.reciteCheck({
        'subject': item.subject,
        'question': item.question,
        'modelAnswer': item.answer,
        'studentAnswer': spoken,
      });
      if (!mounted || session != _voiceSession) return;
      setState(() {
        _reciteResult = res;
        _checkingRecite = false;
      });
    } catch (_) {
      if (!mounted || session != _voiceSession) return;
      final modWords = item.answer
          .split(RegExp(r'\s+'))
          .where((w) => w.length > 2)
          .toList();
      final hit = modWords.where((w) => spoken.contains(w)).length;
      final ratio = modWords.isEmpty ? 0.0 : hit / modWords.length;
      final verdict = ratio >= 0.6
          ? 'correct'
          : (ratio >= 0.25 ? 'half' : 'wrong');
      final badge = verdict == 'correct'
          ? 'صح ✅'
          : (verdict == 'half' ? 'نصف صح 🌓' : 'خطأ ❌');
      setState(() {
        _reciteResult = {
          'verdict': verdict,
          'badge': badge,
          'feedback': 'الجواب النموذجي (مركز الفحص):\n${item.answer}',
        };
        _checkingRecite = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: _segBtn(
                  c: c,
                  label: 'الأسئلة الوزارية (2015–2026)',
                  icon: Icons.school_rounded,
                  active: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _segBtn(
                  c: c,
                  label: 'مولد ورقة الامتحان',
                  icon: Icons.description_rounded,
                  active: _tabIndex == 1,
                  onTap: () {
                    setState(() => _tabIndex = 1);
                    _loadCloudForSubject(_paper.subject);
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _tabIndex == 0
              ? _buildMinisterialViewer(c)
              : PaperGenerator(
                  settings: _paper,
                  pool: _poolFor(_paper.subject),
                  loading: _inFlight.contains(_paper.subject),
                  onSubject: (name) {
                    setState(() => _paper.selectSubject(name));
                    _loadCloudForSubject(name);
                  },
                  onRetry: () =>
                      _loadCloudForSubject(_paper.subject, force: true),
                ),
        ),
      ],
    );
  }

  Widget _segBtn({
    required AppThemeColors c,
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: active ? c.primary : c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? c.primary : c.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: active ? c.onPrimary : c.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: active ? c.onPrimary : c.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinisterialViewer(AppThemeColors c) {
    final items = _filteredQuestions;
    final filters = [
      _chapter,
      _topic,
      _year,
      _round,
    ].where((v) => v != 'الكل').join(' • ');
    final safeIdx = items.isEmpty
        ? 0
        : _currentIndex.clamp(0, items.length - 1);
    final current = items.isEmpty ? null : items[safeIdx];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.verified_rounded, size: 18, color: c.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'أرشيف مركز الفحص وبنك الأسئلة (2015–2026)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.text,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${items.length} سؤال',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'تحديث الأسئلة المرفوعة',
                      onPressed: _loadingCloud
                          ? null
                          : () => _loadCloudForSubject(_subject, force: true),
                      icon: _loadingCloud
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              Icons.sync_rounded,
                              size: 18,
                              color: c.primary,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _subject,
                  decoration: const InputDecoration(
                    labelText: 'المادة',
                    isDense: true,
                  ),
                  items: AppConstants.iraqi6thSubjects
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    final next = v ?? AppConstants.iraqi6thSubjects.first;
                    setState(() {
                      _subject = next;
                      _chapter = 'الكل';
                      _topic = 'الكل';
                      _selectQuestion(0);
                    });
                    _loadCloudForSubject(next);
                  },
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  leading: Icon(Icons.tune_rounded, size: 20, color: c.primary),
                  title: Text(
                    filters.isEmpty ? 'الفصل والموضوع والسنة والدور' : filters,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  childrenPadding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: ValueKey(('chapter', _subject)),
                            initialValue: _chaptersForSubject.contains(_chapter)
                                ? _chapter
                                : 'الكل',
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'الفصل',
                              isDense: true,
                            ),
                            items: _chaptersForSubject
                                .map(
                                  (ch) => DropdownMenuItem(
                                    value: ch,
                                    child: Text(
                                      ch,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() {
                              _chapter = v ?? 'الكل';
                              _topic = 'الكل';
                              _selectQuestion(0);
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: ValueKey((_subject, _chapter)),
                            initialValue: _topicsForChapter.contains(_topic)
                                ? _topic
                                : 'الكل',
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'الموضوع',
                              isDense: true,
                            ),
                            items: _topicsForChapter
                                .map(
                                  (tp) => DropdownMenuItem(
                                    value: tp,
                                    child: Text(
                                      tp,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() {
                              _topic = v ?? 'الكل';
                              _selectQuestion(0);
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _year,
                            decoration: const InputDecoration(
                              labelText: 'السنة',
                              isDense: true,
                            ),
                            items: kMinisterialYears
                                .map(
                                  (y) => DropdownMenuItem(
                                    value: y,
                                    child: Text(y),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() {
                              _year = v ?? 'الكل';
                              _selectQuestion(0);
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _round,
                            decoration: const InputDecoration(
                              labelText: 'الدور',
                              isDense: true,
                            ),
                            items: kMinisterialRounds
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(r),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() {
                              _round = v ?? 'الكل';
                              _selectQuestion(0);
                            }),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          children: [
            for (final entry in ['الكل', 'المحفوظة', 'الصعبة'].indexed)
              ChoiceChip(
                label: Text(entry.$2),
                showCheckmark: false,
                selected: _mode == entry.$1,
                onSelected: (_) => setState(() {
                  _mode = entry.$1;
                  _selectQuestion(0);
                }),
              ),
          ],
        ),
        if (current == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    'لا توجد أسئلة مطابقة لهذا الفلتر حالياً. جرّب اختيار «الكل» في السنة أو الدور.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _chapter = 'الكل';
                      _topic = 'الكل';
                      _mode = 0;
                      _year = 'الكل';
                      _round = 'الكل';
                      _selectQuestion(0);
                    }),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('إعادة ضبط الفلاتر'),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'سؤال ${safeIdx + 1} من ${items.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${current.year} · ${current.round}',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    current.topic == current.chapter
                        ? current.chapter
                        : '${current.chapter} — ${current.topic}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: c.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: (safeIdx + 1) / items.length,
                    minHeight: 2,
                    color: c.primary,
                    backgroundColor: c.border,
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    key: _anchor,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'حفظ السؤال',
                        onPressed: () => _mark(_favorites, current, 1),
                        icon: Icon(
                          _favorites.contains(_id(current))
                              ? Icons.bookmark
                              : Icons.bookmark_outline,
                          color: c.primary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'سؤال صعب',
                        onPressed: () => _mark(_hard, current, 2),
                        icon: Icon(
                          _hard.contains(_id(current))
                              ? Icons.flag
                              : Icons.outlined_flag,
                          color: c.warn,
                        ),
                      ),
                      IconButton(
                        tooltip: 'تصغير الخط',
                        onPressed: _font > 16
                            ? () => setState(() {
                                _font -= 2;
                                _remember();
                              })
                            : null,
                        icon: const Icon(Icons.text_decrease),
                      ),
                      IconButton(
                        tooltip: 'تكبير الخط',
                        onPressed: _font < 26
                            ? () => setState(() {
                                _font += 2;
                                _remember();
                              })
                            : null,
                        icon: const Icon(Icons.text_increase),
                      ),
                    ],
                  ),
                  SelectableText(
                    current.question,
                    style: TextStyle(
                      fontFamily: "Cairo",
                      fontSize: _font.toDouble(),
                      fontWeight: FontWeight.w700,
                      color: c.text,
                      height: 1.85,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              setState(() => _showSolution = !_showSolution),
                          icon: Icon(
                            _showSolution
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _showSolution ? 'إخفاء الحل' : 'أظهر الحل',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _checkingRecite
                              ? null
                              : () => _toggleRecite(current),
                          icon: Icon(
                            _reciting
                                ? Icons.stop_circle_rounded
                                : Icons.mic_rounded,
                            color: _reciting ? c.no : c.primary,
                            size: 18,
                          ),
                          label: Text(
                            _reciting ? 'إيقاف وتصحيح' : 'تسميع صوتي',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_spokenText.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        'إجابتك الصوتية: $_spokenText',
                        style: TextStyle(fontSize: 13, color: c.text),
                      ),
                    ),
                  ],
                  if (_checkingRecite)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  if (_reciteResult != null) ...[
                    const SizedBox(height: 10),
                    _buildReciteResultCard(c, _reciteResult!),
                  ],
                  if (_showSolution) ...[
                    const SizedBox(height: 12),
                    Divider(color: c.border, thickness: .6),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: c.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'الحل النموذجي (مركز الفحص)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.volume_up_rounded,
                                  size: 18,
                                  color: c.primary,
                                ),
                                onPressed: () => _voice.speak(current.answer),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            current.answer,
                            style: TextStyle(
                              fontFamily: "Cairo",
                              fontWeight: FontWeight.w500,
                              fontSize: _font - 1.5,
                              color: c.text,
                              height: 1.9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    runSpacing: 6,
                    children: [
                      TextButton.icon(
                        onPressed: safeIdx > 0
                            ? () => _turn(safeIdx - 1)
                            : null,
                        icon: const Icon(
                          Icons.arrow_back_ios_rounded,
                          size: 15,
                        ),
                        label: const Text('السابق'),
                      ),
                      ElevatedButton.icon(
                        onPressed: safeIdx < items.length - 1
                            ? () => _turn(safeIdx + 1)
                            : null,
                        icon: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 15,
                        ),
                        label: const Text('السؤال التالي'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildReciteResultCard(AppThemeColors c, Map<String, dynamic> res) {
    final verdict = (res['verdict'] ?? 'wrong').toString();
    final badge = (res['badge'] ?? '').toString();
    final feedback = (res['feedback'] ?? '').toString();
    final Color color = verdict == 'correct'
        ? c.ok
        : (verdict == 'half' ? c.gold : c.no);
    final IconData icon = verdict == 'correct'
        ? Icons.check_circle_rounded
        : (verdict == 'half' ? Icons.contrast_rounded : Icons.cancel_rounded);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 8),
              Text(
                badge.isNotEmpty
                    ? badge
                    : (verdict == 'correct'
                          ? 'صح ✅'
                          : verdict == 'half'
                          ? 'نصف صح 🌓'
                          : 'خطأ ❌'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          if (feedback.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              feedback,
              style: TextStyle(fontSize: 13.5, color: c.text, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }
}
