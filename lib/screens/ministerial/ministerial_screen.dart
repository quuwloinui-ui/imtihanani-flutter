import 'package:flutter/material.dart';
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
  const MinisterialScreen({super.key});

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

  // ===== Tab 2: مولد ورقة الامتحان الحقيقي =====
  String _genSubject = AppConstants.iraqi6thSubjects.first;
  String _genBranch = 'العلمي';
  String _genExamType = 'فصلي';
  final Set<String> _selectedChapters = {};
  final Set<String> _selectedTopics = {};
  int _questionCount = 5;
  int _answerCount = 4;
  int _pointsPerQuestion = 20;
  String _durationLabel = 'ثلاث ساعات';
  List<MinisterialQaItem> _generatedPaper = [];
  bool _showPaperAnswers = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadCloudForSubject(_subject);
    });
  }

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  Future<void> _loadCloudForSubject(String subject, {bool force = false}) async {
    await ensureMinisterialQuestionsLoaded();
    if (!force && _cloudCache.containsKey(subject)) return;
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

          final yrMatch = RegExp(r'20(?:1[5-9]|2[0-6])').firstMatch('$yrRaw $ch $qText');
          final year = yrRaw.isNotEmpty ? yrRaw : (yrMatch?.group(0) ?? 'وزاري');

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

          parsed.add(MinisterialQaItem(
            subject: (item['subject'] ?? subject).toString().trim(),
            chapter: ch.isNotEmpty ? ch : 'بنك الأسئلة الوزاري',
            topic: tp.isNotEmpty ? tp : (ch.isNotEmpty ? ch : 'عام'),
            year: year,
            round: round,
            question: qText,
            answer: ansText,
          ));
        }
      }
      if (!mounted) return;
      setState(() {
        _cloudCache[subject] = parsed;
        _loadingCloud = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCloud = false);
    }
  }

  List<MinisterialQaItem> _poolFor(String subject) {
    final cloud = _cloudCache[subject] ?? const <MinisterialQaItem>[];
    final local = kMinisterialQuestions2027.where((q) => q.subject == subject);
    return [...cloud, ...local];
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
    return _poolFor(_subject).where((q) {
      if (_chapter != 'الكل' && q.chapter != _chapter) return false;
      if (_topic != 'الكل' && q.topic != _topic) return false;
      if (_year != 'الكل' && q.year != _year) return false;
      if (_round != 'الكل' && q.round != _round) return false;
      return true;
    }).toList();
  }

  Future<void> _toggleRecite(MinisterialQaItem item) async {
    if (_reciting) {
      await _voice.stopListening();
      if (!mounted) return;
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
        if (!mounted) return;
        setState(() => _spokenText = words);
        if (isFinal) {
          setState(() => _reciting = false);
          if (words.trim().isNotEmpty) {
            _gradeRecitation(item, words.trim());
          }
        }
      },
    );
    if (!ok && mounted) {
      setState(() => _reciting = false);
      showAppToast(context, 'تعذر تفعيل الميكروفون للتسميع الصوتي', isError: true);
    }
  }

  Future<void> _gradeRecitation(MinisterialQaItem item, String spoken) async {
    setState(() => _checkingRecite = true);
    try {
      final res = await AiRepository.instance.reciteCheck({
        'subject': item.subject,
        'question': item.question,
        'modelAnswer': item.answer,
        'studentAnswer': spoken,
      });
      if (!mounted) return;
      setState(() {
        _reciteResult = res;
        _checkingRecite = false;
      });
    } catch (_) {
      if (!mounted) return;
      final modWords = item.answer.split(RegExp(r'\s+')).where((w) => w.length > 2).toList();
      final hit = modWords.where((w) => spoken.contains(w)).length;
      final ratio = modWords.isEmpty ? 0.0 : hit / modWords.length;
      final verdict = ratio >= 0.6 ? 'correct' : (ratio >= 0.25 ? 'half' : 'wrong');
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

  void _generateExamPaper() {
    final subjectPool = _poolFor(_genSubject);
    final primaryPool = subjectPool.where((q) {
      if (_selectedChapters.isNotEmpty && !_selectedChapters.contains(q.chapter)) return false;
      if (_selectedTopics.isNotEmpty && !_selectedTopics.contains(q.topic)) return false;
      return true;
    }).toList();

    final pool = [...primaryPool];
    if (pool.length < _questionCount) {
      for (final q in subjectPool) {
        if (!pool.contains(q)) {
          pool.add(q);
          if (pool.length >= _questionCount) break;
        }
      }
    }

    if (pool.isEmpty) {
      showAppToast(context, 'لا توجد أسئلة مطابقة لهذه المادة حالياً', isError: true);
      return;
    }

    setState(() {
      _showPaperAnswers = false;
      _generatedPaper = pool.take(_questionCount).toList();
      if (_answerCount > _generatedPaper.length) {
        _answerCount = _generatedPaper.length;
      }
    });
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
                    _loadCloudForSubject(_genSubject);
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _tabIndex == 0 ? _buildMinisterialViewer(c) : _buildExamPaperGenerator(c),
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
    final safeIdx = items.isEmpty ? 0 : _currentIndex.clamp(0, items.length - 1);
    final current = items.isEmpty ? null : items[safeIdx];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: c.text),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${items.length} سؤال',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.primary),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'تحديث الأسئلة المرفوعة',
                      onPressed: _loadingCloud ? null : () => _loadCloudForSubject(_subject, force: true),
                      icon: _loadingCloud
                          ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(Icons.sync_rounded, size: 18, color: c.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _subject,
                  decoration: const InputDecoration(labelText: 'المادة', isDense: true),
                  items: AppConstants.iraqi6thSubjects
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    final next = v ?? AppConstants.iraqi6thSubjects.first;
                    setState(() {
                      _subject = next;
                      _chapter = 'الكل';
                      _topic = 'الكل';
                      _currentIndex = 0;
                      _showSolution = false;
                      _reciteResult = null;
                    });
                    _loadCloudForSubject(next);
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _chaptersForSubject.contains(_chapter) ? _chapter : 'الكل',
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'الفصل', isDense: true),
                        items: _chaptersForSubject
                            .map((ch) => DropdownMenuItem(
                                  value: ch,
                                  child: Text(ch, overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() {
                          _chapter = v ?? 'الكل';
                          _topic = 'الكل';
                          _currentIndex = 0;
                          _showSolution = false;
                          _reciteResult = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _topicsForChapter.contains(_topic) ? _topic : 'الكل',
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'الموضوع', isDense: true),
                        items: _topicsForChapter
                            .map((tp) => DropdownMenuItem(
                                  value: tp,
                                  child: Text(tp, overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() {
                          _topic = v ?? 'الكل';
                          _currentIndex = 0;
                          _showSolution = false;
                          _reciteResult = null;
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
                        value: _year,
                        decoration: const InputDecoration(labelText: 'السنة', isDense: true),
                        items: kMinisterialYears
                            .map((y) => DropdownMenuItem(value: y, child: Text(y)))
                            .toList(),
                        onChanged: (v) => setState(() {
                          _year = v ?? 'الكل';
                          _currentIndex = 0;
                          _showSolution = false;
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _round,
                        decoration: const InputDecoration(labelText: 'الدور', isDense: true),
                        items: kMinisterialRounds
                            .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                            .toList(),
                        onChanged: (v) => setState(() {
                          _round = v ?? 'الكل';
                          _currentIndex = 0;
                          _showSolution = false;
                        }),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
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
                      _year = 'الكل';
                      _round = 'الكل';
                      _currentIndex = 0;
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
              side: BorderSide(color: c.primary.withValues(alpha: 0.25)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'سؤال ${safeIdx + 1} من ${items.length}',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c.primary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${current.year} · ${current.round}',
                          textAlign: TextAlign.end,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.gold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${current.chapter} — ${current.topic}',
                    style: TextStyle(fontSize: 11.5, color: c.muted, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    current.question,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.text, height: 1.65),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => setState(() => _showSolution = !_showSolution),
                          icon: Icon(_showSolution ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 18),
                          label: Text(_showSolution ? 'إخفاء الحل' : 'أظهر الحل'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _checkingRecite ? null : () => _toggleRecite(current),
                          icon: Icon(
                            _reciting ? Icons.stop_circle_rounded : Icons.mic_rounded,
                            color: _reciting ? c.no : c.primary,
                            size: 18,
                          ),
                          label: Text(_reciting ? 'إيقاف وتصحيح' : 'تسميع صوتي'),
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
                      child: Text('إجابتك الصوتية: $_spokenText', style: TextStyle(fontSize: 13, color: c.text)),
                    ),
                  ],
                  if (_checkingRecite)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  if (_reciteResult != null) ...[
                    const SizedBox(height: 10),
                    _buildReciteResultCard(c, _reciteResult!),
                  ],
                  if (_showSolution) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.primarySoft.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.verified_rounded, size: 16, color: c.primary),
                              const SizedBox(width: 6),
                              Text('الحل النموذجي (مركز الفحص)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: c.primary)),
                              const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.volume_up_rounded, size: 18, color: c.primary),
                                onPressed: () => _voice.speak(current.answer),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            current.answer,
                            style: TextStyle(fontSize: 14.5, color: c.text, height: 1.7),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: safeIdx > 0
                            ? () => setState(() {
                                  _currentIndex = safeIdx - 1;
                                  _showSolution = false;
                                  _reciteResult = null;
                                  _spokenText = '';
                                })
                            : null,
                        icon: const Icon(Icons.arrow_back_ios_rounded, size: 15),
                        label: const Text('السابق'),
                      ),
                      ElevatedButton.icon(
                        onPressed: safeIdx < items.length - 1
                            ? () => setState(() {
                                  _currentIndex = safeIdx + 1;
                                  _showSolution = false;
                                  _reciteResult = null;
                                  _spokenText = '';
                                })
                            : null,
                        icon: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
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
    final Color color = verdict == 'correct' ? c.ok : (verdict == 'half' ? c.gold : c.no);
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
                badge.isNotEmpty ? badge : (verdict == 'correct' ? 'صح ✅' : verdict == 'half' ? 'نصف صح 🌓' : 'خطأ ❌'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color),
              ),
            ],
          ),
          if (feedback.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(feedback, style: TextStyle(fontSize: 13.5, color: c.text, height: 1.6)),
          ],
        ],
      ),
    );
  }

  Widget _buildExamPaperGenerator(AppThemeColors c) {
    final subjectPool = _poolFor(_genSubject);
    final chapters = <String>{};
    final topics = <String>{};
    for (final q in subjectPool) {
      chapters.add(q.chapter);
      if (_selectedChapters.isEmpty || _selectedChapters.contains(q.chapter)) {
        topics.add(q.topic);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ورقة امتحان بنمط الوزاري الحقيقي',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: c.text),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _genSubject,
                        decoration: const InputDecoration(labelText: 'المادة', isDense: true),
                        items: AppConstants.iraqi6thSubjects
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) {
                          final next = v ?? AppConstants.iraqi6thSubjects.first;
                          setState(() {
                            _genSubject = next;
                            _selectedChapters.clear();
                            _selectedTopics.clear();
                          });
                          _loadCloudForSubject(next);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _genBranch,
                        decoration: const InputDecoration(labelText: 'الفرع', isDense: true),
                        items: const ['العلمي', 'الأدبي']
                            .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                            .toList(),
                        onChanged: (v) => setState(() => _genBranch = v ?? 'العلمي'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('نوع الامتحان', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.muted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ['شهري', 'فصلي', 'نصف السنة', 'وزاري شامل'].map((t) {
                    final sel = _genExamType == t;
                    return ChoiceChip(
                      label: Text(t),
                      selected: sel,
                      onSelected: (_) => setState(() => _genExamType = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Text(
                  'اختر الفصول:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: chapters.map((ch) {
                    final sel = _selectedChapters.contains(ch);
                    return FilterChip(
                      label: Text(ch, style: const TextStyle(fontSize: 11.5)),
                      selected: sel,
                      onSelected: (v) => setState(() {
                        if (v) {
                          _selectedChapters.add(ch);
                        } else {
                          _selectedChapters.remove(ch);
                        }
                      }),
                    );
                  }).toList(),
                ),
                if (topics.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('المواضيع (اختياري):', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: topics.map((tp) {
                      final sel = _selectedTopics.contains(tp);
                      return FilterChip(
                        label: Text(tp, style: const TextStyle(fontSize: 11.5)),
                        selected: sel,
                        onSelected: (v) => setState(() {
                          if (v) {
                            _selectedTopics.add(tp);
                          } else {
                            _selectedTopics.remove(tp);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text('الأسئلة: $_questionCount', style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
                          IconButton(
                            onPressed: _questionCount > 2 ? () => setState(() => _questionCount--) : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          IconButton(
                            onPressed: _questionCount < 8 ? () => setState(() => _questionCount++) : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          Text('يجيب عن: $_answerCount', style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
                          IconButton(
                            onPressed: _answerCount > 1 ? () => setState(() => _answerCount--) : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          IconButton(
                            onPressed: _answerCount < _questionCount ? () => setState(() => _answerCount++) : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [10, 20, 25].map((pts) {
                    return ChoiceChip(
                      label: Text('$pts درجة'),
                      selected: _pointsPerQuestion == pts,
                      onSelected: (_) => setState(() => _pointsPerQuestion = pts),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: ['ساعة', 'ساعة ونصف', 'ساعتان', 'ثلاث ساعات'].map((d) {
                    return ChoiceChip(
                      label: Text(d),
                      selected: _durationLabel == d,
                      onSelected: (_) => setState(() => _durationLabel = d),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _generateExamPaper,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('أنشئ ورقة الامتحان الآن'),
                ),
              ],
            ),
          ),
        ),
        if (_generatedPaper.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildOfficialPaperSheet(c),
        ],
      ],
    );
  }

  Widget _buildOfficialPaperSheet(AppThemeColors c) {
    final totalMarks = _answerCount * _pointsPerQuestion;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black87, width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('الدراسة: الإعدادية', style: TextStyle(color: Colors.black87, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    Text('المادة: $_genSubject', style: const TextStyle(color: Colors.black87, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    Text('الصف: السادس الإعدادي / $_genBranch', style: const TextStyle(color: Colors.black87, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F4C81),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'منصة امتحاناتي',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('($_genExamType)', style: const TextStyle(color: Colors.black54, fontSize: 11, fontWeight: FontWeight.w700)),
                ],
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('بنمط الامتحان الوزاري', style: TextStyle(color: Colors.black87, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    Text('الوقت: $_durationLabel', style: const TextStyle(color: Colors.black87, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    Text('الدرجة الكلية: $totalMarks', style: const TextStyle(color: Colors.black87, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(color: Colors.black54, height: 18),
          const Row(
            children: [
              Expanded(child: Text('اسم الطالب: ....................................', style: TextStyle(color: Colors.black87, fontSize: 11.5))),
              Expanded(child: Text('الرقم الامتحاني: ....................', textAlign: TextAlign.end, style: TextStyle(color: Colors.black87, fontSize: 11.5))),
            ],
          ),
          const Divider(color: Colors.black54, height: 18),
          Text(
            'ملاحظة: الإجابة عن $_answerCount أسئلة فقط، ولكل سؤال $_pointsPerQuestion درجة.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _generatedPaper.length; i++) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('س${i + 1}: ', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 13.5)),
                      Expanded(
                        child: Text(_generatedPaper[i].question, style: const TextStyle(color: Colors.black87, fontSize: 13.5, height: 1.55)),
                      ),
                      Text('($_pointsPerQuestion درجة)', style: const TextStyle(color: Colors.black54, fontSize: 11, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  if (_showPaperAnswers) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF93C5FD)),
                      ),
                      child: Text(
                        'الإجابة النموذجية (${_generatedPaper[i].year} ${_generatedPaper[i].round}):\n${_generatedPaper[i].answer}',
                        style: const TextStyle(color: Color(0xFF1E3A8A), fontSize: 12.5, height: 1.55),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const Divider(color: Colors.black45, height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F4C81),
              foregroundColor: Colors.white,
            ),
            onPressed: () => setState(() => _showPaperAnswers = !_showPaperAnswers),
            icon: Icon(_showPaperAnswers ? Icons.visibility_off_rounded : Icons.verified_rounded),
            label: Text(_showPaperAnswers ? 'إخفاء الإجابات النموذجية' : 'أظهر الإجابة النموذجية (مركز الفحص حصراً)'),
          ),
        ],
      ),
    );
  }
}
