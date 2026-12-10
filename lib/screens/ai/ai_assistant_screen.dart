import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/app_log.dart';
import '../../core/utils/image_helper.dart';
import '../../models/exam_model.dart';
import '../../models/quiz_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dream_radar_provider.dart';
import '../../providers/student_exams_provider.dart';
import '../../repositories/ai_repository.dart';
import '../../services/ai_voice_service.dart';
import '../../widgets/status_tag.dart';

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

  final AiVoiceService _voice = AiVoiceService();
  bool _autoSpeak = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final name = auth.user?.name ?? '';
    if (auth.user?.role == 'student') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<StudentExamsProvider>().load(auth);
          context
              .read<DreamRadarProvider>()
              .ensureLoaded(auth.user?.code ?? 'guest');
        }
      });
    }
    _messages.add(
      AiChatMessage(
        text:
            'أهلاً${name.isNotEmpty ? " يا $name" : ""}! 👋\nاكتب سؤالك في أي مادة من مواد السادس الإعدادي أو أرفق صورة للحل والتصحيح.',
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
    return 'الهدف: ${dream.selectedCollege.name} | '
        'المعدل المتوقع: ${dream.predictedAverage.toStringAsFixed(1)}% من ${dream.targetAverage.toStringAsFixed(1)}%';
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
      if (modeOverride != null) _activeMode = modeOverride;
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
        if (mounted && context.read<AuthProvider>().user?.role == 'student')
          'dreamContext': _buildDreamContext(context.read<DreamRadarProvider>()),
      });
      reply = (res['reply'] ?? '').toString().trim();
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
      } else {
        reply = _localFallback(text, mode);
      }
    } catch (e, st) {
      AppLog.error('ai_assistant_screen', e, st);
      reply = _localFallback(text, mode);
    }

    if (!mounted) return;
    setState(() {
      _messages.add(AiChatMessage(
        text: reply,
        isUser: false,
        at: DateTime.now(),
        generatedImageBytes: genImgBytes,
      ));
      _thinking = false;
    });
    _scrollToBottom();
    if (_autoSpeak) {
      _voice.speak(reply);
    }
  }

  String _localFallback(String q, String mode) {
    if (mode == 'motivate' || q.contains('حفز') || q.contains('تعب')) {
      return 'أنت قدّها يا بطل السادس! 💪\nركّز اليوم على خطوة واحدة واضحة، وكل ساعة دراسة الآن تقرّبك من معدلك وحلمك بإذن الله.';
    }
    if (mode == 'grade' || q.contains('صحح')) {
      return 'اكتب إجابتك أو أرفق صورة الورقة وسأصححها لك مباشرة مع توضيح تقسيم الدرجة.';
    }
    return 'تأكد من اتصالك بالإنترنت وأعد إرسال سؤالك وسأشرحه لك بأسلوب مبسط وواضح.';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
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
                  const Text('😅', style: TextStyle(fontSize: 48)),
                  const SizedBox(height: 12),
                  Text(
                    'خلص امتحان وتعال 😅',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: c.text),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يتوقف المساعد الذكي مؤقتاً أثناء وجود امتحان مفتوح لم تسلّمه بعد.',
                    style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.5),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.read<StudentExamsProvider>().load(auth),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('تحديث بعد التسليم'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isSubscribed = auth.user?.subStatus == 'active';

    return Column(
      children: [
        // شريط علوي بسيط ومريح
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
          child: Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: c.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'المساعد الذكي',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800, color: c.text),
                ),
              ),
              if (auth.user?.role == 'student')
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    isSubscribed ? 'مشترك: 2 سؤال/د' : 'مجاني: 1 سؤال/د',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ),
              IconButton(
                tooltip: _autoSpeak ? 'إيقاف النطق التلقائي' : 'نطق الردود تلقائياً',
                onPressed: () {
                  setState(() => _autoSpeak = !_autoSpeak);
                  if (!_autoSpeak) _voice.stopSpeaking();
                },
                icon: Icon(
                  _autoSpeak ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  color: _autoSpeak ? c.primary : c.muted,
                  size: 20,
                ),
              ),
              IconButton(
                tooltip: 'محادثة جديدة',
                onPressed: () {
                  _voice.stopSpeaking();
                  setState(() {
                    _messages.removeRange(1, _messages.length);
                  });
                },
                icon: Icon(Icons.refresh_rounded, color: c.muted, size: 20),
              ),
            ],
          ),
        ),

        // 3 خيارات بسيطة للوضع
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              for (final item in const [
                ('study', 'شرح مبسط'),
                ('grade', 'تصحيح حل'),
                ('motivate', 'تحفيز'),
              ]) ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _activeMode = item.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _activeMode == item.$1 ? c.primary : c.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _activeMode == item.$1 ? c.primary : c.border,
                          ),
                        ),
                        child: Text(
                          item.$2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color:
                                _activeMode == item.$1 ? c.onPrimary : c.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // مساحة الدردشة النظيفة
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
                    child: Text('جارٍ الكتابة…',
                        style: TextStyle(color: c.muted, fontSize: 13.5)),
                  ),
                );
              }
              final m = _messages[i];
              final showQuickStarters = !m.isUser && i == 0 && _messages.length == 1;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: m.isUser
                        ? AlignmentDirectional.centerStart
                        : AlignmentDirectional.centerEnd,
                    child: GestureDetector(
                      onLongPress: () {
                        Clipboard.setData(ClipboardData(text: m.text));
                        showAppToast(context, 'تم نسخ النص');
                      },
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.84,
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: m.isUser ? c.primary : c.surface,
                          borderRadius: BorderRadius.circular(18),
                          border:
                              m.isUser ? null : Border.all(color: c.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (m.imageBytes != null) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(m.imageBytes!,
                                    height: 150, fit: BoxFit.cover),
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
                                  height: 1.6,
                                ),
                              )
                            else
                              _AiReplyCards(text: m.text, c: c),
                            if (!m.isUser && i > 0) ...[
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
                                            size: 14, color: c.primary),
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
                  ),
                  if (showQuickStarters) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('اشرح لي موضوعاً',
                              style: TextStyle(fontSize: 12.5)),
                          onPressed: () => _send(
                            'اشرح لي أهم نقاط الفصل الأول في الفيزياء بأسلوب مبسط.',
                            'study',
                          ),
                        ),
                        ActionChip(
                          label: const Text('صحّح إجابتي',
                              style: TextStyle(fontSize: 12.5)),
                          onPressed: () => _send(
                            'أريدك أن تصحّح لي إجابتي خطوة بخطوة حسب ضوابط مركز الفحص.',
                            'grade',
                          ),
                        ),
                        ActionChip(
                          label: const Text('حفّزني للدراسة',
                              style: TextStyle(fontSize: 12.5)),
                          onPressed: () => _send(
                            'أحتاج كلمة تشجيعية تساعدني على الاستمرار في الدراسة اليوم.',
                            'motivate',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ),

        // شريط الإدخال البسيط
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          decoration: BoxDecoration(
            color: c.bg,
            border: Border(top: BorderSide(color: c.border.withValues(alpha: 0.6))),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_pendingImageBytes != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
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
                            width: 36, height: 36, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('صورة جاهزة للإرسال',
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
                    icon: Icon(Icons.add_photo_alternate_outlined, color: c.primary),
                    tooltip: 'إرفاق صورة',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLines: 3,
                      minLines: 1,
                      decoration: InputDecoration(
                        hintText: 'اكتب سؤالك هنا…',
                        filled: true,
                        fillColor: c.surface,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: c.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: c.border),
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  ValueListenableBuilder<bool>(
                    valueListenable: _voice.isListening,
                    builder: (_, listening, __) => IconButton(
                      onPressed: _thinking ? null : _toggleMic,
                      tooltip: listening ? 'إيقاف وإرسال' : 'تحدث بالصوت',
                      icon: Icon(
                        listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                        color: listening ? c.no : c.primary,
                      ),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: _thinking ? null : () => _send(),
                    style: IconButton.styleFrom(
                      backgroundColor: c.primary,
                      foregroundColor: c.onPrimary,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 20),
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
    final isWarning = block.contains('تنبيه وزاري') ||
        block.contains('فخ وزاري') ||
        block.contains('خصم الدرج');
    final isSteps = block.contains('خطوات الحل') ||
        block.contains('الحل الوزاري') ||
        RegExp(r'^1[\.\)]\s', multiLine: true).hasMatch(block);

    if (!isWarning && !isSteps) {
      return SelectableText(
        block,
        style: TextStyle(fontSize: 14.5, color: c.text, height: 1.7),
      );
    }

    final Color bg = isWarning
        ? c.gold.withValues(alpha: 0.12)
        : c.primarySoft.withValues(alpha: 0.45);
    final Color accent = isWarning ? c.gold : c.primary;
    final IconData icon =
        isWarning ? Icons.tips_and_updates_rounded : Icons.fact_check_rounded;
    final String badge = isWarning ? 'تنبيه وزاري' : 'خطوات الحل';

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
          SelectableText(
            block,
            style: TextStyle(
              fontSize: 14,
              color: c.text,
              height: 1.65,
            ),
          ),
        ],
      ),
    );
  }
}
