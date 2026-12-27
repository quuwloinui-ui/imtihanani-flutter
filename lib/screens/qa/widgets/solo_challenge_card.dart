part of 'booklet_qa_widgets.dart';

class SoloChallengeQuestionCard extends StatefulWidget {
  const SoloChallengeQuestionCard({
    super.key,
    required this.colors,
    required this.controller,
    required this.canManage,
    this.onEdit,
    this.onDelete,
  });

  final AppThemeColors colors;
  final BookletQaController controller;
  final bool canManage;
  final void Function(BankQuestionModel q)? onEdit;
  final void Function(BankQuestionModel q)? onDelete;

  @override
  State<SoloChallengeQuestionCard> createState() =>
      _SoloChallengeQuestionCardState();
}

class _SoloChallengeQuestionCardState extends State<SoloChallengeQuestionCard> {
  final TextEditingController _writtenCtrl = TextEditingController();
  final AiVoiceService _voice = AiVoiceService();
  final SelfVoiceRecorderService _selfVoice = SelfVoiceRecorderService();
  String _lastQId = '';
  int _answerMode = 4; // 4: بطاقة حفظ, 5: سجّل وقارن, 0: اختيارات, 1: صح وخطأ, 2: كتابة, 3: تسميع صوتي
  bool _listening = false;
  bool _speakingQ = false;
  String? _voiceStatus;
  bool? _tfPicked;
  bool _flashcardFlipped = false;
  bool _selfRecording = false;
  bool _selfPlaying = false;
  String? _selfRecordedPath;
  double _selfSpeed = 1.0;
  int _recordSeconds = 0;
  Timer? _recTimer;
  late final ConfettiController _confetti;
  String? _cheerMessage;
  int _lastCelebratedCorrect = 0;

  static const List<String> _cheerPhrases = [
    'عاشت إيدك! مستواك يتصاعد 🌟',
    'ممتاز، خطوة أقرب للـ 100! ✨',
    'تذكّر رائع، استمر بهذا التركيز 💪',
    'أداء بطل! كل سؤال يفرق 🎯',
  ];

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(milliseconds: 900));
  }

  @override
  void dispose() {
    _recTimer?.cancel();
    _confetti.dispose();
    _writtenCtrl.dispose();
    _voice.dispose();
    _selfVoice.dispose();
    super.dispose();
  }

  Future<void> _toggleSelfRecord(String qId) async {
    if (_selfRecording) {
      _recTimer?.cancel();
      final path = await _selfVoice.stopRecording();
      if (mounted) {
        setState(() {
          _selfRecording = false;
          _selfRecordedPath = path;
        });
      }
      return;
    }
    await _selfVoice.stopPlayback();
    final ok = await _selfVoice.startRecording(qId);
    if (!mounted) return;
    if (!ok) {
      widget.controller.onMessage(
        'تعذّر الوصول للميكروفون، تأكد من الصلاحية',
        isError: true,
      );
      return;
    }
    _recTimer?.cancel();
    setState(() {
      _selfRecording = true;
      _selfPlaying = false;
      _selfRecordedPath = null;
      _recordSeconds = 0;
    });
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _selfRecording) {
        setState(() => _recordSeconds++);
      }
    });
  }

  Future<void> _toggleSelfPlay() async {
    if (_selfPlaying) {
      await _selfVoice.stopPlayback();
      if (mounted) setState(() => _selfPlaying = false);
      return;
    }
    setState(() => _selfPlaying = true);
    final ok = await _selfVoice.playRecording(
      speed: _selfSpeed,
      onComplete: () {
        if (mounted) setState(() => _selfPlaying = false);
      },
    );
    if (!ok && mounted) {
      setState(() => _selfPlaying = false);
      widget.controller.onMessage('تعذّر تشغيل التسجيل', isError: true);
    }
  }

  Widget _flashcardRateBtn({
    required String label,
    required String sub,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: fg.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: fg.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleSpeakQuestion(String text) async {
    if (_speakingQ) {
      await _voice.stopSpeaking();
      if (mounted) setState(() => _speakingQ = false);
      return;
    }
    setState(() => _speakingQ = true);
    await _voice.speak(
      text,
      onComplete: () {
        if (mounted) setState(() => _speakingQ = false);
      },
    );
  }

  Future<void> _toggleVoiceRecite() async {
    if (_listening) {
      await _voice.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() {
      _listening = true;
      _voiceStatus = 'تحدّث الآن بإجابتك بوضوح…';
    });
    final ok = await _voice.startListening(
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() {
          _writtenCtrl.text = text;
          if (isFinal) {
            _listening = false;
            _voiceStatus = 'تم التقاط إجابتك، اضغط تصحيح التسميع';
          }
        });
      },
    );
    if (!ok && mounted) {
      setState(() {
        _listening = false;
        _voiceStatus = 'تعذّر تشغيل الميكروفون؛ تأكد من منح الإذن';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final ctrl = widget.controller;
    final q = ctrl.currentQuestion;
    if (q == null) return const SizedBox.shrink();

    if (ctrl.sessionCorrect > _lastCelebratedCorrect) {
      _lastCelebratedCorrect = ctrl.sessionCorrect;
      if (ctrl.sessionCorrect == 1 || ctrl.sessionCorrect % 3 == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _confetti.play();
          setState(() {
            _cheerMessage =
                _cheerPhrases[ctrl.sessionCorrect % _cheerPhrases.length];
          });
        });
      }
    }

    if (_lastQId != q.id) {
      _lastQId = q.id;
      _writtenCtrl.clear();
      _tfPicked = null;
      _flashcardFlipped = false;
      _selfRecordedPath = null;
      _selfPlaying = false;
      _recordSeconds = 0;
      _recTimer?.cancel();
      if (_selfRecording) {
        _selfVoice.stopRecording();
        _selfRecording = false;
      }
      _selfVoice.stopPlayback();
      _voiceStatus = null;
      if (_listening) {
        _voice.stopListening();
        _listening = false;
      }
      if (_speakingQ) {
        _voice.stopSpeaking();
        _speakingQ = false;
      }
      if ((q.options.isEmpty && _answerMode == 0) ||
          _answerMode == 1 ||
          _answerMode == 3) {
        _answerMode = 4;
      }
    }

    final total = ctrl.totalFiltered > 0
        ? ctrl.totalFiltered
        : ctrl.questions.length;
    final currentNum = ctrl.currentIndex + 1;
    final graded = ctrl.gradedResults[q.id];
    final answered = ctrl.isQuestionAnswered(q.id);
    final isCorrect = graded?['correct'] == true;
    final feedback = (graded?['feedback'] ?? '').toString();
    final serverCorrectIdx = (graded?['correctIndex'] as num?)?.toInt();
    final correctIdx = serverCorrectIdx ?? q.correctIndex;
    final picked = ctrl.pickedOpt[q.id];
    final hasNext =
        ctrl.currentIndex + 1 < ctrl.questions.length || ctrl.hasMore;

    final modeTabs = <(int, String, IconData)>[
      (4, 'بطاقة حفظ', Icons.style_rounded),
      (5, 'سجّل وقارن', Icons.graphic_eq_rounded),
      if (q.options.isNotEmpty) (0, 'اختيارات', Icons.checklist_rounded),
      (2, 'كتابة', Icons.keyboard_alt_outlined),
    ];

    // True/False statement derivation for ALL questions (MCQ + written)
    bool tfIsTrueStatement = true;
    String tfStatement = '';
    if (q.options.isNotEmpty) {
      final safeCorrect =
          (q.correctIndex >= 0 && q.correctIndex < q.options.length)
          ? q.correctIndex
          : 0;
      final showTrue = q.id.hashCode.isEven || q.options.length < 2;
      if (showTrue) {
        tfIsTrueStatement = true;
        tfStatement = q.options[safeCorrect];
      } else {
        tfIsTrueStatement = false;
        tfStatement = q.options[(safeCorrect + 1) % q.options.length];
      }
    } else {
      final trueAns = q.modelAnswer.trim();
      final showTrue = q.id.hashCode.isEven;
      if (showTrue || trueAns.isEmpty) {
        tfIsTrueStatement = true;
        tfStatement = trueAns.isNotEmpty
            ? trueAns
            : 'راجع الجواب النموذجي في الملزمة';
      } else {
        // Pick a plausible distractor from the same chapter or subject
        String? distractor;
        final sameChap = ctrl.questions
            .where(
              (other) =>
                  other.id != q.id &&
                  other.subject == q.subject &&
                  other.chapter == q.chapter &&
                  other.modelAnswer.trim().isNotEmpty &&
                  other.modelAnswer.trim() != trueAns,
            )
            .toList();
        if (sameChap.isNotEmpty) {
          distractor = sameChap[q.id.hashCode.abs() % sameChap.length]
              .modelAnswer
              .trim();
        } else {
          final sameSubj = ctrl.questions
              .where(
                (other) =>
                    other.id != q.id &&
                    other.subject == q.subject &&
                    other.modelAnswer.trim().isNotEmpty &&
                    other.modelAnswer.trim() != trueAns,
              )
              .toList();
          if (sameSubj.isNotEmpty) {
            distractor = sameSubj[q.id.hashCode.abs() % sameSubj.length]
                .modelAnswer
                .trim();
          }
        }
        if (distractor != null && distractor.isNotEmpty) {
          tfIsTrueStatement = false;
          tfStatement = distractor;
        } else {
          tfIsTrueStatement = true;
          tfStatement = trueAns;
        }
      }
    }

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_cheerMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: c.okBg.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.ok.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      _cheerMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.ok,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Text(
                      'سؤال $currentNum من $total',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (ctrl.srsDueCount > 0)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => ctrl.setSrsDueOnly(!ctrl.srsDueOnly),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: ctrl.srsDueOnly ? c.ok : c.okBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.repeat_rounded,
                                size: 13,
                                color: ctrl.srsDueOnly ? Colors.white : c.ok,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${ctrl.srsDueCount} للإعادة',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: ctrl.srsDueOnly ? Colors.white : c.ok,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0,
                      end: total > 0
                          ? (currentNum / total).clamp(0.0, 1.0)
                          : 0.0,
                    ),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    builder: (_, val, __) => LinearProgressIndicator(
                      value: val,
                      minHeight: 5,
                      backgroundColor: c.border.withValues(alpha: 0.45),
                      valueColor: AlwaysStoppedAnimation<Color>(c.primary),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    StatusTag(q.subject, tone: TagTone.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        q.chapter,
                        style: TextStyle(
                          fontSize: 12,
                          color: c.muted,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: _speakingQ ? 'إيقاف القراءة' : 'استماع للسؤال',
                      icon: Icon(
                        _speakingQ
                            ? Icons.stop_circle_rounded
                            : Icons.volume_up_rounded,
                        size: 22,
                        color: _speakingQ ? c.no : c.primary,
                      ),
                      onPressed: () => _toggleSpeakQuestion(q.text),
                      visualDensity: VisualDensity.compact,
                    ),
                    if (widget.canManage) ...[
                      IconButton(
                        tooltip: 'تعديل السؤال',
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: c.primary,
                        ),
                        onPressed: widget.onEdit != null
                            ? () => widget.onEdit!(q)
                            : null,
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        tooltip: 'حذف السؤال',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: c.no,
                        ),
                        onPressed: widget.onDelete != null
                            ? () => widget.onDelete!(q)
                            : null,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: modeTabs.map((m) {
                      final selected = _answerMode == m.$1;
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: InkWell(
                          onTap: answered
                              ? null
                              : () => setState(() => _answerMode = m.$1),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected ? c.primarySoft : c.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected ? c.primary : c.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  m.$3,
                                  size: 15,
                                  color: selected ? c.primary : c.muted,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  m.$2,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: selected ? c.primary : c.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                if (_answerMode != 4 && _answerMode != 5) ...[
                  MathRichText(
                    q.text,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_answerMode == 5) ...[
                  // نمط سجّل صوتك واستمع لنفسك وقارن مع الحل النموذجي
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MathRichText(
                          q.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_selfRecordedPath == null && !answered) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 22,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: _selfRecording
                            ? c.noBg.withValues(alpha: 0.45)
                            : c.primarySoft.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: (_selfRecording ? c.no : c.primary).withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _selfRecording
                                ? 'جاري تسجيل إجابتك… (${_recordSeconds.toString().padLeft(2, '0')} ث)'
                                : 'سجل إجابتك بصوتك لتسمعها وتقارنها بالحل',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: _selfRecording ? c.no : c.text,
                            ),
                          ),
                          const SizedBox(height: 16),
                          InkWell(
                            onTap: () => _toggleSelfRecord(q.id),
                            customBorder: const CircleBorder(),
                            child: AnimatedScale(
                              scale: _selfRecording ? 1.12 : 1.0,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutBack,
                              child: Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _selfRecording
                                      ? c.no
                                      : const Color(0xFFE91E63),
                                  boxShadow: c.shadows,
                                ),
                                child: Icon(
                                  _selfRecording
                                      ? Icons.stop_rounded
                                      : Icons.mic_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _selfRecording
                                ? 'اضغط للإيقاف وعرض الحل'
                                : 'اضغط لبدء التسجيل',
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // عرض الإجابة الصحيحة + مشغل صوت الطالب
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.okBg.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.ok.withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 18,
                                color: c.ok,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'الإجابة الصحيحة',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: c.ok,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            q.modelAnswer.trim().isNotEmpty
                                ? q.modelAnswer.trim()
                                : (q.options.isNotEmpty &&
                                          q.correctIndex >= 0 &&
                                          q.correctIndex < q.options.length
                                      ? q.options[q.correctIndex]
                                      : 'راجع الحل النموذجي في الملزمة'),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: c.text,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.primarySoft.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.volume_up_rounded,
                                size: 18,
                                color: c.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'استمع لإجابتك ($_recordSecondsث)',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: _toggleSelfPlay,
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.primary,
                              ),
                              child: Icon(
                                _selfPlaying
                                    ? Icons.stop_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [1.0, 1.5, 2.0].map((spd) {
                              final active = _selfSpeed == spd;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: ChoiceChip(
                                  selected: active,
                                  label: Text(
                                    spd == 1.0
                                        ? 'x1'
                                        : (spd == 1.5 ? 'x1.5' : 'x2'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) async {
                                    setState(() => _selfSpeed = spd);
                                    await _selfVoice.setSpeed(spd);
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    if (!answered) ...[
                      const SizedBox(height: 14),
                      Text(
                        'كيف كانت إجابتك؟',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _flashcardRateBtn(
                            label: 'ممتاز',
                            sub: 'كاملة',
                            bg: c.okBg,
                            fg: c.ok,
                            onTap: () => ctrl.submitFlashcardRating(q, 4),
                          ),
                          const SizedBox(width: 6),
                          _flashcardRateBtn(
                            label: 'جيد',
                            sub: 'قريبة',
                            bg: c.primarySoft,
                            fg: c.primary,
                            onTap: () => ctrl.submitFlashcardRating(q, 3),
                          ),
                          const SizedBox(width: 6),
                          _flashcardRateBtn(
                            label: 'جزئي',
                            sub: 'ناقصة',
                            bg: Colors.amber.withValues(alpha: 0.16),
                            fg: Colors.amber.shade800,
                            onTap: () => ctrl.submitFlashcardRating(q, 2),
                          ),
                          const SizedBox(width: 6),
                          _flashcardRateBtn(
                            label: 'سيء',
                            sub: 'إعادة',
                            bg: c.noBg,
                            fg: c.no,
                            onTap: () => ctrl.submitFlashcardRating(q, 1),
                          ),
                        ],
                      ),
                    ],
                  ],
                ] else if (_answerMode == 4) ...[
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: !_flashcardFlipped && !answered
                        ? Container(
                            key: ValueKey('fc_front_${q.id}'),
                            width: double.infinity,
                            constraints: const BoxConstraints(minHeight: 190),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: c.border),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Icon(
                                      Icons.menu_book_rounded,
                                      size: 18,
                                      color: c.primary,
                                    ),
                                    Text(
                                      'الجهة الأمامية',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                                MathRichText(
                                  q.text,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: c.text,
                                    height: 1.6,
                                  ),
                                ),
                                const SizedBox(height: 22),
                              ],
                            ),
                          )
                        : Container(
                            key: ValueKey('fc_back_${q.id}'),
                            width: double.infinity,
                            constraints: const BoxConstraints(minHeight: 190),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: c.primarySoft.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: c.primary.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Icon(
                                      Icons.visibility_rounded,
                                      size: 18,
                                      color: c.primary,
                                    ),
                                    Text(
                                      'الجهة الخلفية',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: c.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  q.modelAnswer.trim().isNotEmpty
                                      ? q.modelAnswer.trim()
                                      : (q.options.isNotEmpty &&
                                                q.correctIndex >= 0 &&
                                                q.correctIndex <
                                                    q.options.length
                                            ? q.options[q.correctIndex]
                                            : 'راجع الحل النموذجي في الملزمة'),
                                  textAlign: TextAlign.start,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                    height: 1.65,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                  if (!answered && !_flashcardFlipped)
                    ElevatedButton.icon(
                      onPressed: () => setState(() => _flashcardFlipped = true),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.visibility_rounded, size: 20),
                      label: const Text(
                        'إظهار الجواب',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  else if (!answered && _flashcardFlipped) ...[
                    Text(
                      'شكد كان التذكر واضح؟',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _flashcardRateBtn(
                          label: 'سهل',
                          sub: 'واضحة',
                          bg: c.okBg,
                          fg: c.ok,
                          onTap: () => ctrl.submitFlashcardRating(q, 4),
                        ),
                        const SizedBox(width: 6),
                        _flashcardRateBtn(
                          label: 'جيد',
                          sub: 'تذكرت',
                          bg: c.primarySoft,
                          fg: c.primary,
                          onTap: () => ctrl.submitFlashcardRating(q, 3),
                        ),
                        const SizedBox(width: 6),
                        _flashcardRateBtn(
                          label: 'صعب',
                          sub: 'بصعوبة',
                          bg: Colors.amber.withValues(alpha: 0.16),
                          fg: Colors.amber.shade800,
                          onTap: () => ctrl.submitFlashcardRating(q, 2),
                        ),
                        const SizedBox(width: 6),
                        _flashcardRateBtn(
                          label: 'مرة ثانية',
                          sub: 'ضعيفة',
                          bg: c.noBg,
                          fg: c.no,
                          onTap: () => ctrl.submitFlashcardRating(q, 1),
                        ),
                      ],
                    ),
                  ],
                ] else if (_answerMode == 0 && q.options.isNotEmpty) ...[
                  ...q.options.asMap().entries.map((opt) {
                    final i = opt.key;
                    final isThisCorrect = answered && i == correctIdx;
                    final isThisPicked = picked == i;
                    Color border = c.border;
                    Color bg = c.surface;
                    if (isThisCorrect) {
                      border = c.ok;
                      bg = c.okBg;
                    } else if (answered && isThisPicked && !isThisCorrect) {
                      border = c.no;
                      bg = c.noBg;
                    }
                    return InkWell(
                      onTap: (!answered && !ctrl.checking)
                          ? () => ctrl.submitSoloMcq(q, i)
                          : null,
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: border,
                            width: isThisCorrect || isThisPicked ? 2 : 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                opt.value,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: isThisPicked || isThisCorrect
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (isThisCorrect)
                              Icon(
                                Icons.check_circle_rounded,
                                color: c.ok,
                                size: 22,
                              )
                            else if (answered && isThisPicked && !isThisCorrect)
                              Icon(Icons.cancel_rounded, color: c.no, size: 22)
                            else
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c.muted,
                                    width: 1.6,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ] else if (_answerMode == 1) ...[
                  if (tfStatement.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.primarySoft.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        'هل الإجابة الصحيحة هي: «$tfStatement»؟',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: (!answered && !ctrl.checking)
                              ? () {
                                  setState(() => _tfPicked = true);
                                  ctrl.submitSoloTrueFalse(
                                    q,
                                    pickedTrue: true,
                                    statementIsTrue: tfIsTrueStatement,
                                    statementText: tfStatement,
                                  );
                                }
                              : null,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: answered && _tfPicked == true
                                  ? (isCorrect ? c.okBg : c.noBg)
                                  : c.okBg.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: answered && _tfPicked == true
                                    ? (isCorrect ? c.ok : c.no)
                                    : c.ok.withValues(alpha: 0.5),
                                width: 1.6,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: c.ok,
                                  size: 28,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'صح',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: c.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: (!answered && !ctrl.checking)
                              ? () {
                                  setState(() => _tfPicked = false);
                                  ctrl.submitSoloTrueFalse(
                                    q,
                                    pickedTrue: false,
                                    statementIsTrue: tfIsTrueStatement,
                                    statementText: tfStatement,
                                  );
                                }
                              : null,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: answered && _tfPicked == false
                                  ? (isCorrect ? c.okBg : c.noBg)
                                  : c.noBg.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: answered && _tfPicked == false
                                    ? (isCorrect ? c.ok : c.no)
                                    : c.no.withValues(alpha: 0.5),
                                width: 1.6,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.cancel_rounded,
                                  color: c.no,
                                  size: 28,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'خطأ',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: c.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (_answerMode == 3) ...[
                  if (!answered) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _listening
                            ? c.noBg.withValues(alpha: 0.5)
                            : c.primarySoft.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (_listening ? c.no : c.primary).withValues(
                            alpha: 0.45,
                          ),
                        ),
                      ),
                      child: Column(
                        children: [
                          ElevatedButton.icon(
                            onPressed: ctrl.checking
                                ? null
                                : _toggleVoiceRecite,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _listening ? c.no : c.primary,
                              minimumSize: const Size(double.infinity, 48),
                            ),
                            icon: Icon(
                              _listening
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded,
                            ),
                            label: Text(
                              _listening
                                  ? 'إيقاف التسجيل الصوتي'
                                  : 'اضغط للتسميع بصوتك 🎤',
                            ),
                          ),
                          if (_voiceStatus != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _voiceStatus!,
                              style: TextStyle(
                                fontSize: 12,
                                color: c.muted,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _writtenCtrl,
                      maxLines: 3,
                      enabled: !ctrl.checking,
                      decoration: const InputDecoration(
                        labelText:
                            'نص التسميع الصوتي (يمكنك التعديل قبل التصحيح)',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: ctrl.checking
                                ? null
                                : () => ctrl.submitSoloWritten(
                                    q,
                                    _writtenCtrl.text,
                                  ),
                            icon: ctrl.checking
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.fact_check_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              ctrl.checking ? 'جارٍ التصحيح…' : 'تصحيح التسميع',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: ctrl.checking
                              ? null
                              : () => ctrl.giveUpSolo(q),
                          icon: const Icon(Icons.visibility_rounded, size: 18),
                          label: const Text('الحل'),
                        ),
                      ],
                    ),
                  ],
                ] else ...[
                  if (!answered) ...[
                    TextField(
                      controller: _writtenCtrl,
                      maxLines: 3,
                      enabled: !ctrl.checking,
                      decoration: const InputDecoration(
                        labelText: 'اكتب إجابتك بالكيبورد هنا للتصحيح الفوري…',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: ctrl.checking
                                ? null
                                : () => ctrl.submitSoloWritten(
                                    q,
                                    _writtenCtrl.text,
                                  ),
                            icon: ctrl.checking
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.fact_check_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              ctrl.checking ? 'جارٍ التصحيح…' : 'تصحيح إجابتي',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: ctrl.checking
                              ? null
                              : () => ctrl.giveUpSolo(q),
                          icon: const Icon(Icons.visibility_rounded, size: 18),
                          label: const Text('الحل'),
                        ),
                      ],
                    ),
                  ],
                ],
                if (ctrl.checking && (_answerMode == 0 || _answerMode == 1))
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (answered) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isCorrect ? c.okBg : c.noBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (isCorrect ? c.ok : c.no).withValues(
                          alpha: 0.45,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCorrect
                              ? 'أحسنت! إجابة صحيحة ✓ (+${graded?['score'] ?? q.points} نقطة)'
                              : 'تحتاج مراجعة · أُضيفت لقائمة المراجعة (قارن إجابتك بالحل)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: isCorrect ? c.ok : c.no,
                          ),
                        ),
                        if (feedback.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          MathRichText(
                            feedback,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: c.text,
                              height: 1.5,
                            ),
                          ),
                        ],
                        if (_answerMode == 0 || _answerMode == 1) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (!isCorrect)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => ctrl.overrideSoloResult(
                                      q,
                                      markCorrect: true,
                                    ),
                                    icon: Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 17,
                                      color: c.ok,
                                    ),
                                    label: Text(
                                      'إجابتي مطابقة للمعنى ✓',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: c.ok,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => ctrl.overrideSoloResult(
                                      q,
                                      markCorrect: false,
                                    ),
                                    icon: Icon(
                                      Icons.replay_rounded,
                                      size: 17,
                                      color: c.no,
                                    ),
                                    label: Text(
                                      'أحتاج مراجعتها ↺',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: c.no,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (ctrl.currentIndex > 0)
                      OutlinedButton.icon(
                        onPressed: ctrl.prevSoloQuestion,
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: const Text('السابق'),
                      ),
                    if (ctrl.currentIndex > 0) const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: (answered && hasNext && !ctrl.loadingMore)
                            ? ctrl.nextSoloQuestion
                            : null,
                        icon: ctrl.loadingMore
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.arrow_back_rounded, size: 18),
                        label: Text(
                          ctrl.loadingMore
                              ? 'جارٍ التحميل…'
                              : (hasNext ? 'السؤال التالي' : 'انتهت الأسئلة'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        IgnorePointer(
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 14,
            emissionFrequency: 0.05,
            gravity: 0.25,
            colors: [
              c.primary,
              c.ok,
              const Color(0xFF81A69B),
              const Color(0xFFD4AF37),
            ],
          ),
        ),
      ],
    );
  }
}
