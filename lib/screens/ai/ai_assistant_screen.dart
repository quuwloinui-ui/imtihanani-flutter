import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_gateway.dart';
import '../../repositories/ai_repository.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/image_helper.dart';
import '../../models/quiz_model.dart';
import '../../models/exam_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dream_radar_provider.dart';
import '../../providers/student_exams_provider.dart';
import '../../services/ai_voice_service.dart';
import '../../widgets/status_tag.dart';
import '../../core/utils/app_log.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();
  final List<AiChatMessage> _messages = [];
  bool _thinking = false;
  Uint8List? _pendingImageBytes;
  String _activeMode = 'study';

  bool _generateImageMode = false;
  Map<String, dynamic>? _aiProfile;
  int? _trialRemaining;
  final AiVoiceService _voice = AiVoiceService();
  bool _autoSpeak = true;
  bool _liveVoiceMode = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final name = auth.user?.name ?? '';
    if (auth.user?.role == 'student') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<StudentExamsProvider>().load(auth);
          context.read<DreamRadarProvider>().ensureLoaded(auth.user?.code ?? 'guest');
          _loadAiProfile();
        }
      });
    }
    _messages.add(
      AiChatMessage(
        text:
            'أهلاً بك${name.isNotEmpty ? " يا $name" : ""}! 🎓\nأنا المساعد الذكي المحدّث بمحرك Gemini 4 والمخصّص بالكامل لمنهج السادس الإعدادي في العراق — دفعة 2027 وضوابط مركز الفحص.\n\nأساعدك في:\n• شرح وحل المسائل الوزارية بخط واضح ومرتب\n• تشخيص أخطائك وتحليل إجاباتك خطوة بخطوة\n• توليد صور ومخططات توضيحية للمنهج',
        isUser: false,
        at: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _voice.dispose();
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _buildDreamContext(DreamRadarProvider dream) {
    final pending = dream.weeklyTasks.where((t) => !t.done).toList();
    final doneCount = dream.weeklyTasks.length - pending.length;
    final tasksStr = pending
        .take(3)
        .map((t) => '${t.subject}: ${t.title}')
        .join(' | ');
    return 'اللقب/الهدف: ${dream.selectedProfession.professionName} | '
        'الكلية المستهدفة: ${dream.selectedCollege.name} | '
        'المعدل المتوقع: ${dream.predictedAverage.toStringAsFixed(1)}% من ${dream.targetAverage.toStringAsFixed(1)}% | '
        'الاقتراب من الحلم: ${dream.readinessPercent.toStringAsFixed(0)}% | '
        'المهام المنجزة: $doneCount من ${dream.weeklyTasks.length}'
        '${tasksStr.isNotEmpty ? " | مهام متبقية: $tasksStr" : ""}';
  }

  void _speakDreamBriefing(DreamRadarProvider dream, String userName) {
    final pending = dream.weeklyTasks.where((t) => !t.done).toList();
    final profTitle = dream.selectedProfession.professionName;
    final ready = dream.readinessPercent.toStringAsFixed(0);
    final gap = dream.gapToTarget;
    final gapText = gap <= 0
        ? 'أنت حالياً محقق لمعدل ${dream.selectedCollege.name}، حافظ على مستواك!'
        : 'تحتاج فقط ${gap.toStringAsFixed(1)} درجة للوصول إلى ${dream.selectedCollege.name}.';
    final taskText = pending.isEmpty
        ? 'أنجزت كل مهامك الأسبوعية بنجاح!'
        : 'لديك ${pending.length} مهام متبقية، أهمها: ${pending.first.title} في ${pending.first.subject}.';
    final answered = _aiProfile?['totalAnswered'] ?? 0;
    final acc = _aiProfile?['accuracy'] ?? 0;
    final brief =
        'أهلاً يا $profTitle $userName. نسبة اقترابك من حلمك هي $ready بالمئة. $gapText '
        'حللت حتى الآن $answered سؤال بدقة $acc بالمئة. $taskText';
    _voice.speak(brief);
  }

  Future<void> _toggleLiveVoice() async {
    final next = !_liveVoiceMode;
    setState(() {
      _liveVoiceMode = next;
      if (next) _autoSpeak = true;
    });
    if (!next) {
      await _voice.stopSpeaking();
      await _voice.stopListening();
      return;
    }
    await _toggleMic();
  }

  Future<void> _toggleMic() async {
    if (_voice.isListening.value) {
      await _voice.stopListening();
      if (_ctrl.text.trim().isNotEmpty) {
        _send();
      }
      return;
    }
    final ok = await _voice.startListening(
      onResult: (words, isFinal) {
        if (!mounted) return;
        _ctrl.text = words;
        _ctrl.selection = TextSelection.fromPosition(
          TextPosition(offset: _ctrl.text.length),
        );
        if (isFinal && words.trim().isNotEmpty && !_thinking) {
          _send();
        }
      },
    );
    if (!ok && mounted) {
      showAppToast(context, 'تعذر تفعيل الميكروفون أو إذن الصوت', isError: true);
    }
  }

  Future<void> _loadAiProfile() async {
    try {
      final res = await AiRepository.instance.profile();
      if (!mounted) return;
      if (res['profile'] is Map) {
        final prof = Map<String, dynamic>.from(res['profile']);
        final used = (prof['trialAiUsed'] as num?)?.toInt();
        setState(() {
          _aiProfile = prof;
          if (used != null) _trialRemaining = (2 - used).clamp(0, 2);
        });
      }
    } catch (_) {}
  }

  Future<void> _pickImage() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    try {
      final raw = await file.readAsBytes();
      final b64 = await compute(ImageHelper.compressChatImageBase64, raw);
      final compressed = base64Decode(b64);
      if (mounted) {
        setState(() => _pendingImageBytes = compressed);
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _send([String? preset, String? modeOverride]) async {
    final text = (preset ?? _ctrl.text).trim();
    final imgBytes = _pendingImageBytes;
    if ((text.isEmpty && imgBytes == null) || _thinking) return;
    if (preset == null) _ctrl.clear();

    final mode = modeOverride ?? _activeMode;
    setState(() {
      _messages.add(AiChatMessage(
        text: text.isEmpty ? '📷 صورة للحل أو التصحيح' : text,
        isUser: true,
        at: DateTime.now(),
        imageBytes: imgBytes,
      ));
      _pendingImageBytes = null;
      _thinking = true;
    });
    _scrollToBottom();

    String reply;
    Uint8List? genImgBytes;
    try {
      final history = _messages
          .take(_messages.length > 10 ? 10 : _messages.length)
          .map((m) => {'role': m.isUser ? 'user' : 'model', 'text': m.text})
          .toList();
      final res = await AiRepository.instance.ask({
        'message': text.isEmpty
            ? 'حلّ أو صحّح ما في هذه الصورة حسب منهج السادس إعدادي العراقي'
            : text,
        'mode': mode,
        'history': history,
        if (imgBytes != null) 'img': base64Encode(imgBytes),
        if (_generateImageMode) 'generateImage': true,
        if (mounted && context.read<AuthProvider>().user?.role == 'student')
          'dreamContext': _buildDreamContext(context.read<DreamRadarProvider>()),
      });
      reply = (res['reply'] ?? '').toString().trim();
      if (res['trialRemaining'] is num && mounted) {
        setState(() => _trialRemaining = (res['trialRemaining'] as num).toInt());
      }
      final genB64 = (res['generatedImage'] ?? '').toString().trim();
      if (genB64.isNotEmpty) {
        try {
          genImgBytes = base64Decode(genB64);
        } catch (e, st) {
          AppLog.error('ai_assistant.decode_image', e, st);
        }
      }
      if (reply.isEmpty) reply = _localFallback(text, mode);
    } on ApiException catch (e) {
      if (e.statusCode == 429) {
        reply = e.message;
        if (e.message.contains('التجريبية') && mounted) {
          setState(() => _trialRemaining = 0);
        }
      } else {
        reply = _localFallback(text, mode);
      }
    } catch (e, st) {
      AppLog.error('ai_assistant_screen', e, st);
      reply = _localFallback(text, mode);
    }

    if (!mounted) return;
    setState(() {
      _messages.add(AiChatMessage(text: reply, isUser: false, at: DateTime.now(), generatedImageBytes: genImgBytes));
      _generateImageMode = false;
      _thinking = false;
    });
    _scrollToBottom();
    if (_autoSpeak || _liveVoiceMode) {
      _voice.speak(
        reply,
        onComplete: () {
          if (mounted && _liveVoiceMode && !_thinking) {
            _toggleMic();
          }
        },
      );
    }
  }

  String _localFallback(String q, String mode) {
    if (mode == 'motivate' ||
        q.contains('حفز') ||
        q.contains('تعب') ||
        q.contains('خوف')) {
      return 'أنت بطل يا طالب السادس! 💪✨\nتعب اليوم هو راحة وفرحة يوم النتائج بإذن الله. لا تقارن نفسك بأحد، ركّز فقط على إنجاز صفحة واحدة أو فصل واحد اليوم، والخطوات الصغيرة المتواصلة هي التي تصنع المعدلات العالية. استعن بالله وابدأ الآن!';
    }
    if (mode == 'schedule' || q.contains('جدول')) {
      return 'نموذج جدول مقترح للسادس إعدادي (العراق) 📅:\n• 6:00 – 8:00 ص: مادة حفظية/مركّزة (أحياء أو أدب/إنكليزي)\n• 9:00 – 12:00 ظ: مادة علمية (رياضيات أو كيمياء/فيزياء)\n• استراحة وغداء (12:00 – 2:30)\n• 2:30 – 5:00 م: حل وزاريات ومسائل المادة العلمية الثانية\n• 6:30 – 8:30 م: مراجعة ما دُرِس اليوم + قراءة إسلامية/قواعد\n• 9:00 م: نوم مبكر لاستعادة التركيز.\n(أضف مفتاح `GEMINI_API_KEY` في الخادم ليصمم لك المساعد جدولاً مخصصاً حسب ساعاتك وموادك!).';
    }
    if (mode == 'grade' || q.contains('صحح')) {
      return 'لتصحيح اختبارك آلياً وإعطائك الدرجة الوزارية والتفصيل، اكتب إجابتك أو صوّر الورقة 📷 وتأكد من تفعيل `GEMINI_API_KEY` على الخادم.';
    }
    if (q.contains('تسليم') || q.contains('رفع') || q.contains('مشكلة')) {
      return 'لحل مشاكل التسليم:\n1. تأكد من فتح الامتحان عندما يكون «مفتوح الآن».\n2. استخدم «+ من المعرض» أو «📸 الكاميرا» لرفع كل صفحة.\n3. إن تعثرت صورة اضغط «إعادة»، ثم «إنهاء التسليم» بعد اكتمال العدّاد.';
    }
    return 'لتفعيل الذكاء الاصطناعي الكامل لمنهج السادس إعدادي العراقي (شرح + تصحيح صور + جداول مخصصة)، تأكد من إضافة `GEMINI_API_KEY` في إعدادات Cloudflare Worker.';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final auth = context.watch<AuthProvider>();
    final examsProv = context.watch<StudentExamsProvider>();
    final dream = context.watch<DreamRadarProvider>();
    final nowMs = auth.nowMs();
    final hasOpenExam = auth.user?.role == 'student' &&
        examsProv.exams.any((e) =>
            e.statusAt(nowMs) == ExamStatus.open &&
            !examsProv.mine.containsKey(e.id));

    if (hasOpenExam) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('😅', style: TextStyle(fontSize: 52)),
                  const SizedBox(height: 12),
                  Text(
                    'خلص امتحان وتعال 😅',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: c.text),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يُمنع استخدام المساعد الذكي أثناء وجود امتحان مفتوح لم تسلّمه بعد.\n'
                    'بمجرد أن تنتهي من تسليم امتحانك سأكون جاهزاً فوراً لعمل جدول ذكي وطمأنتك ومساعدتك!',
                    style:
                        TextStyle(fontSize: 13.5, color: c.muted, height: 1.5),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.read<StudentExamsProvider>().load(auth),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('تحديث بعد تسليم الامتحان'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('✦ المساعد الصوتي الذكي',
                    style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: c.text)),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  backgroundColor: _liveVoiceMode ? c.noBg : c.primarySoft,
                ),
                onPressed: _toggleLiveVoice,
                icon: Icon(
                  _liveVoiceMode ? Icons.graphic_eq_rounded : Icons.record_voice_over_rounded,
                  size: 17,
                  color: _liveVoiceMode ? c.no : c.primary,
                ),
                label: Text(
                  _liveVoiceMode ? 'إيقاف الصوت' : 'محادثة صوتية',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _liveVoiceMode ? c.no : c.primary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: _autoSpeak ? 'إيقاف النطق التلقائي' : 'تفعيل النطق التلقائي',
                onPressed: () {
                  setState(() => _autoSpeak = !_autoSpeak);
                  if (!_autoSpeak) _voice.stopSpeaking();
                },
                icon: Icon(
                  _autoSpeak ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  color: _autoSpeak ? c.primary : c.muted,
                  size: 21,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  _voice.stopSpeaking();
                  setState(() {
                    _messages.removeRange(1, _messages.length);
                  });
                },
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('جديد'),
              ),
            ],
          ),
        ),
        if (auth.user?.role == 'student')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.primary.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.psychology_rounded,
                          size: 18, color: c.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'حلمك: ${dream.selectedCollege.name} (${dream.readinessPercent.toStringAsFixed(0)}%) · المهام المتبقية: ${dream.weeklyTasks.where((t) => !t.done).length}',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: c.text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: _voice.isSpeaking,
                        builder: (_, speaking, __) => TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => speaking
                              ? _voice.stopSpeaking()
                              : _speakDreamBriefing(
                                  dream, auth.user?.name ?? ''),
                          icon: Icon(
                            speaking
                                ? Icons.stop_circle_rounded
                                : Icons.record_voice_over_rounded,
                            size: 17,
                            color: c.primary,
                          ),
                          label: Text(
                            speaking ? 'إيقاف' : 'اسمع تقريرك',
                            style: TextStyle(fontSize: 11.5, color: c.primary),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (dream.readinessPercent / 100.0).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: c.surface,
                      color: c.primary,
                    ),
                  ),
                  if (_aiProfile != null &&
                      ((_aiProfile!['totalAnswered'] as num?) ?? 0) > 0) ...[
                    const SizedBox(height: 5),
                    Text(
                      'بنك س&ج: ${_aiProfile!['totalAnswered']} سؤال · دقة ${_aiProfile!['accuracy']}% · سلسلة ${_aiProfile!['bestStreak']} 🔥',
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ActionChip(
                          avatar: Icon(Icons.track_changes_rounded,
                              size: 16, color: c.primary),
                          label: const Text('تقدمي وحلمي',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _send(
                            'أخبرني بتقدمي الحالي ومهامي المتبقية وكم اقتربت من حلمي وماذا أفعل اليوم',
                            'study',
                          ),
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.analytics_rounded,
                              size: 16, color: c.primary),
                          label: const Text('تحليل أخطائي',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _send(
                            'حلّل أخطائي المسجلة في بنك الأسئلة واشرح لي سبب كل خطأ وكيف أتجنبه',
                            'grade',
                          ),
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.event_note_rounded,
                              size: 16, color: c.primary),
                          label: const Text('خطة مراجعة لنقاط الضعف',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _send(
                            'اعتماداً على نقاط ضعفي المسجلة في حسابي، صمّم لي خطة مراجعة مركزة ومختصرة',
                            'schedule',
                          ),
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.bolt_rounded,
                              size: 16, color: c.primary),
                          label: const Text('اختبرني بنقاط ضعفي',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _send(
                            'اسألني سؤالاً وزارياً تجريبياً من أضعف فصل عندي لتقويتي فيه',
                            'study',
                          ),
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.fact_check_rounded,
                              size: 16, color: c.primary),
                          label: const Text('صحّح حلي الوزاري',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _send(
                            'أريدك أن تصحّح لي حلي وفق ضوابط مركز الفحص وتبيّن لي أين تُخصم الدرجات',
                            'grade',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final item in const [
                        ('study', 'شرح مبسط', Icons.auto_stories_rounded),
                        ('grade', 'تصحيح وزاري', Icons.fact_check_rounded),
                        ('schedule', 'خطة مراجعة', Icons.event_note_rounded),
                        ('motivate', 'تحفيز', Icons.favorite_rounded),
                      ]) ...[
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            avatar: Icon(
                              item.$3,
                              size: 15,
                              color: _activeMode == item.$1 ? c.onPrimary : c.primary,
                            ),
                            label: Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _activeMode == item.$1 ? c.onPrimary : c.text,
                              ),
                            ),
                            selected: _activeMode == item.$1,
                            selectedColor: c.primary,
                            backgroundColor: c.surface,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setState(() => _activeMode = item.$1),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (auth.user?.role == 'student')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    auth.user?.subStatus == 'trial'
                        ? 'التجريبية: ${_trialRemaining ?? 2}/2'
                        : 'سؤال/دقيقة',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            itemCount: _messages.length + (_thinking ? 1 : 0),
            itemBuilder: (context, i) {
              if (_thinking && i == _messages.length) {
                return Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.border),
                    ),
                    child: Text('يفكّر المساعد… ⏳',
                        style: TextStyle(color: c.muted)),
                  ),
                );
              }
              final m = _messages[i];
              return Align(
                alignment: m.isUser
                    ? AlignmentDirectional.centerStart
                    : AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: m.text));
                    showAppToast(context, 'تم نسخ الرد');
                  },
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.82,
                    ),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: m.isUser ? c.primary : c.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: m.isUser ? null : Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (m.imageBytes != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(m.imageBytes!,
                                height: 160, fit: BoxFit.cover),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (m.generatedImageBytes != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(m.generatedImageBytes!,
                                width: double.infinity, fit: BoxFit.cover),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (m.isUser)
                          SelectableText(
                            m.text,
                            style: TextStyle(
                              fontSize: 14.5,
                              color: c.onPrimary,
                              height: 1.65,
                            ),
                          )
                        else
                          _AiReplyCards(text: m.text, c: c),
                        if (!m.isUser) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: InkWell(
                              onTap: () => _voice.speak(m.text),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.volume_up_rounded,
                                        size: 15, color: c.primary),
                                    const SizedBox(width: 4),
                                    Text('استمع',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: c.primary)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          color: c.bg,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_pendingImageBytes != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.memory(_pendingImageBytes!,
                            width: 38, height: 38, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('صورة جاهزة للإرسال (حل أو تصحيح)',
                            style: TextStyle(color: c.primary, fontSize: 12.5)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () =>
                            setState(() => _pendingImageBytes = null),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  IconButton(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    tooltip: 'إرفاق صورة سؤال أو إجابة لتحليلها وتشخيص الأخطاء',
                  ),
                  IconButton(
                    onPressed: () => setState(() => _generateImageMode = !_generateImageMode),
                    icon: Icon(
                      Icons.brush_rounded,
                      color: _generateImageMode ? c.gold : c.muted,
                    ),
                    tooltip: 'توليد صورة أو مخطط توضيحي',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLines: 3,
                      minLines: 1,
                      decoration: InputDecoration(
                        hintText: _generateImageMode
                            ? 'صف الصورة أو المخطط المطلوب توليده…'
                            : 'اسأل في منهج 2027 أو أرفق إجابتك لتحليلها…',
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  ValueListenableBuilder<bool>(
                    valueListenable: _voice.isListening,
                    builder: (_, listening, __) => IconButton(
                      onPressed: _thinking ? null : _toggleMic,
                      tooltip: listening ? 'إيقاف التسجيل وإرسال' : 'تحدث بالصوت',
                      icon: Icon(
                        listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                        color: listening ? c.no : c.primary,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _thinking ? null : () => _send(),
                    child: const Text(AppStrings.send),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}


class _AiReplyCards extends StatelessWidget {
  final String text;
  final dynamic c;

  const _AiReplyCards({required this.text, required this.c});

  @override
  Widget build(BuildContext context) {
    final blocks = text
        .split(RegExp(r'\n{2,}'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (blocks.isEmpty) {
      return SelectableText(
        text,
        style: TextStyle(fontSize: 14.5, color: c.text, height: 1.65),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          _buildBlockCard(blocks[i]),
          if (i < blocks.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildBlockCard(String block) {
    final lower = block;
    final isWarning = lower.contains('تنبيه وزاري') ||
        lower.contains('فخ وزاري') ||
        lower.contains('انتبه') ||
        lower.contains('خصم الدرج');
    final isSteps = lower.contains('خطوات الحل') ||
        lower.contains('الحل الوزاري') ||
        RegExp(r'^1[\.\)]\s', multiLine: true).hasMatch(block);
    final isQuiz = lower.contains('اختبر نفسك') || lower.contains('سؤال سريع');
    final isFormula = !isSteps &&
        !isWarning &&
        !isQuiz &&
        block.contains('=') &&
        (block.contains('Δ') ||
            block.contains('÷') ||
            block.contains('×') ||
            block.contains('²') ||
            block.contains('³'));

    if (!isWarning && !isSteps && !isQuiz && !isFormula) {
      return SelectableText(
        block,
        style: TextStyle(fontSize: 14.5, color: c.text, height: 1.7),
      );
    }

    Color bg = c.primarySoft.withValues(alpha: 0.45);
    Color accent = c.primary;
    IconData icon = Icons.auto_stories_rounded;
    String? badge;

    if (isWarning) {
      bg = c.gold.withValues(alpha: 0.12);
      accent = c.gold;
      icon = Icons.tips_and_updates_rounded;
      badge = 'تنبيه وزاري';
    } else if (isQuiz) {
      bg = c.primarySoft.withValues(alpha: 0.65);
      accent = c.primary;
      icon = Icons.quiz_rounded;
      badge = 'اختبر نفسك';
    } else if (isFormula) {
      bg = c.bg;
      accent = c.primary;
      icon = Icons.functions_rounded;
      badge = 'القانون / المعادلة';
    } else if (isSteps) {
      bg = c.primarySoft.withValues(alpha: 0.35);
      accent = c.primary;
      icon = Icons.fact_check_rounded;
      badge = 'خطوات الحل';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (badge != null) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: accent),
                const SizedBox(width: 5),
                Text(
                  badge,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
          ],
          SelectableText(
            block,
            style: TextStyle(
              fontSize: 14,
              color: c.text,
              height: 1.65,
              fontWeight: isFormula ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
