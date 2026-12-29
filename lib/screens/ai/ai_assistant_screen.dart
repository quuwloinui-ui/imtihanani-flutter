import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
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

import '../../services/student_intent.dart';
import '../../widgets/status_tag.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key, this.coachBuilder});
  // SmartCoach owns exam loading and supplies the dashboard above the conversation.
  final Widget Function(Widget quickActions)? coachBuilder;

  static void clearMessages() =>
      _AiAssistantScreenState._persistedMessages.clear();

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final _focus = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();
  static final List<AiChatMessage> _persistedMessages = [];
  List<AiChatMessage> get _messages => _persistedMessages;
  bool _thinking = false;
  Uint8List? _pendingImageBytes;
  String _activeMode = 'study';
  Timer? _streamTimer;

  final AiVoiceService _voice = AiVoiceService();
  bool _autoSpeak = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    if (widget.coachBuilder == null && auth.user?.role == 'student') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<StudentExamsProvider>().ensureRecent(auth);
          context.read<DreamRadarProvider>().ensureLoaded(
            auth.user?.code ?? 'guest',
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _streamTimer?.cancel();
    _voice.dispose();
    _focus.dispose();
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _detectMode(String text, Uint8List? imgBytes) {
    if (imgBytes != null ||
        text.contains('صحح') ||
        text.contains('تصحيح') ||
        text.contains('إجابتي') ||
        text.contains('حلي')) {
      return 'grade';
    }
    if (text.contains('حفز') ||
        text.contains('تحفيز') ||
        text.contains('تعب') ||
        text.contains('ملل') ||
        text.contains('خايف')) {
      return 'motivate';
    }
    return _activeMode;
  }

  String _buildDreamContext(DreamRadarProvider dream) {
    return 'الهدف: ${dream.selectedCollege.name} | '
        'المعدل المتوقع: ${dream.predictedAverage.toStringAsFixed(1)}% من ${dream.targetAverage.toStringAsFixed(1)}%';
  }

  void _showImageSourcePicker() {
    final c = context.read<ThemeProvider>().colors(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.camera_alt_rounded, color: c.primary),
                title: const Text('التقاط صورة بالكاميرا'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library_rounded, color: c.primary),
                title: const Text('اختيار صورة من المعرض'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleMic() async {
    if (_voice.isListening.value) {
      await _voice.stopListening();
      if (_ctrl.text.trim().isNotEmpty) {
        unawaited(_send());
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
      showAppToast(
        context,
        'تعذر تفعيل الميكروفون أو إذن الصوت',
        isError: true,
      );
    }
  }

  Future<void> _pickImage([ImageSource source = ImageSource.gallery]) async {
    final file = await _picker.pickImage(source: source);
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

    final mode = modeOverride ?? _detectMode(text, imgBytes);
    setState(() {
      if (modeOverride != null) _activeMode = modeOverride;
      _messages.add(
        AiChatMessage(
          text: text.isEmpty ? '📷 صورة للحل أو التصحيح' : text,
          isUser: true,
          at: DateTime.now(),
          imageBytes: imgBytes,
        ),
      );
      _pendingImageBytes = null;
      _thinking = true;
    });
    _scrollToBottom();

    String reply = '';

    Uint8List? genImgBytes;

    final intent = StudentIntentDetector.detect(text);
    try {
      final prior = _messages.length > 1
          ? _messages.sublist(0, _messages.length - 1)
          : const <AiChatMessage>[];
      final recent = prior.length > 10
          ? prior.sublist(prior.length - 10)
          : prior;
      final history = recent
          .map((m) => {'role': m.isUser ? 'user' : 'model', 'text': m.text})
          .toList();
      final res = await AiRepository.instance.ask({
        'message': text.isEmpty
            ? 'حلّ أو صحّح ما في هذه الصورة حسب منهج السادس إعدادي العراقي'
            : text,
        'mode': mode,
        'history': history,
        if (imgBytes != null) 'img': base64Encode(imgBytes),
        // نية الطالب (اشرح/بسّط/لخّص...) ليكتب الخادم رداً بالأسلوب والطول المناسبين
        if (intent != StudentIntent.none) 'intent': intent.name,
        if (mounted && context.read<AuthProvider>().user?.role == 'student')
          'dreamContext': _buildDreamContext(
            context.read<DreamRadarProvider>(),
          ),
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
      if (reply.isEmpty) {
        reply = 'تعذّر الحصول على رد أونلاين. تحقق من الاتصال وأعد المحاولة.';
      }
    } on ApiException catch (e) {
      if (e.statusCode == 429) {
        reply = e.message;
      } else {
        reply = 'تعذّر الحصول على رد أونلاين. تحقق من الاتصال وأعد المحاولة.';
      }
    } catch (e, st) {
      AppLog.error('ai_assistant_screen', e, st);
      reply = 'تعذّر الحصول على رد أونلاين. تحقق من الاتصال وأعد المحاولة.';
    }

    if (!mounted) return;
    _streamTimer?.cancel();
    final words = reply.split(RegExp(r'\s+'));
    if (words.length <= 3) {
      setState(() {
        _messages.add(
          AiChatMessage(
            text: reply,
            isUser: false,
            at: DateTime.now(),
            generatedImageBytes: genImgBytes,
          ),
        );
        _thinking = false;
      });
      _scrollToBottom();
    } else {
      final msgAt = DateTime.now();
      var wordCount = 1;
      setState(() {
        _messages.add(
          AiChatMessage(
            text: words.first,
            isUser: false,
            at: msgAt,
            generatedImageBytes: genImgBytes,
          ),
        );
        _thinking = false;
      });
      final msgIdx = _messages.length - 1;
      _scrollToBottom();
      _streamTimer = Timer.periodic(const Duration(milliseconds: 22), (t) {
        if (!mounted || msgIdx >= _messages.length) {
          t.cancel();
          return;
        }
        wordCount = (wordCount + 2).clamp(1, words.length);
        setState(() {
          _messages[msgIdx] = AiChatMessage(
            text: wordCount >= words.length
                ? reply
                : words.take(wordCount).join(' '),
            isUser: false,
            at: msgAt,
            generatedImageBytes: wordCount >= words.length ? genImgBytes : null,
          );
        });
        if (wordCount % 8 == 0 || wordCount >= words.length) {
          _scrollToBottom();
        }
        if (wordCount >= words.length) {
          t.cancel();
        }
      });
    }
    if (_autoSpeak) {
      unawaited(_voice.speak(reply));
    }
  }

  void _draft(String prefix) {
    const prompts = [
      'لخّص لي أهم النقاط الوزارية في فصل ',
      'اختبرني بخمسة أسئلة قصيرة، سؤالاً واحداً كل مرة، في فصل ',
    ];
    var topic = _ctrl.text;
    for (final prompt in prompts) {
      if (topic.startsWith(prompt)) {
        topic = topic.substring(prompt.length);
        break;
      }
    }
    final text = prompts[prefix == 'summary' ? 0 : 1] + topic;
    _ctrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _focus.requestFocus();
  }

  Widget _quickActions(BuildContext context) {
    final colors = context.watch<ThemeProvider>().colors(context);
    Widget action(
      String key,
      String title,
      String hint,
      IconData icon,
      Color tint,
    ) => Expanded(
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: _thinking ? null : () => _draft(key),
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                colors.tileIcon(icon, tint),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colors.text,
                  ),
                ),
                Text(hint, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          action(
            'summary',
            'لخّص الفصل',
            'نقاط وزارية مركّزة',
            Icons.notes_rounded,
            colors.primary,
          ),
          const SizedBox(width: 12),
          action(
            'quiz',
            'اختبرني سريعاً',
            '٥ أسئلة قصيرة',
            Icons.help_outline_rounded,
            colors.no,
          ),
        ],
      ),
    );
  }

  Widget _chatViewport(Color background, bool coach, Widget list) {
    if (!coach) return list;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          list,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 22,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _scrollCtrl,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [background, background.withValues(alpha: 0)],
                    ),
                  ),
                ),
                builder: (context, edge) =>
                    _scrollCtrl.hasClients && _scrollCtrl.offset > 0
                    ? edge!
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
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
    final hasOpenExam =
        auth.user?.role == 'student' &&
        examsProv.exams.any(
          (e) =>
              e.statusAt(nowMs) == ExamStatus.open &&
              !(examsProv.mine[e.id]?.done ?? false),
        );

    final dashboard = widget.coachBuilder;
    if (hasOpenExam) {
      final lock = Center(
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
                      color: c.text,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يتوقف المساعد الذكي مؤقتاً أثناء وجود امتحان مفتوح لم تسلّمه بعد.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: c.muted,
                      height: 1.5,
                    ),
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
      if (dashboard != null) {
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [dashboard(const SizedBox.shrink()), lock],
        );
      }
      return lock;
    }

    final studentName = (auth.user?.name ?? '').trim();
    final student = auth.user?.role == 'student';
    const quota = Text('المساعد الأونلاين · سؤالان في الساعة');

    return Container(
      color: c.bg,
      child: Column(
        children: [
          if (student && dashboard == null) quota,
          if (_messages.isNotEmpty && dashboard == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 12, 4),
              child: Row(
                children: [
                  _CompanionAvatar(size: 34, c: c, isThinking: _thinking),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'مساعدك الخاص في امتحاناتي',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        Text(
                          _thinking
                              ? 'يفكّر معك الآن…'
                              : 'يرافقك في رحلتك الدراسية',
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _autoSpeak
                        ? 'إيقاف النطق التلقائي'
                        : 'نطق الردود تلقائياً',
                    onPressed: () {
                      setState(() => _autoSpeak = !_autoSpeak);
                      if (!_autoSpeak) _voice.stopSpeaking();
                    },
                    icon: Icon(
                      _autoSpeak
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      color: _autoSpeak ? c.primary : c.muted,
                      size: 19,
                    ),
                  ),
                  IconButton(
                    tooltip: 'محادثة جديدة',
                    onPressed: () {
                      _streamTimer?.cancel();
                      _voice.stopSpeaking();
                      setState(() {
                        _messages.clear();
                        _thinking = false;
                      });
                    },
                    icon: Icon(Icons.refresh_rounded, color: c.muted, size: 19),
                  ),
                ],
              ),
            ),

          // مساحة الدردشة أو الشخصية الترحيبية المتحركة
          Expanded(
            child: _messages.isEmpty && dashboard == null
                ? _CompanionWelcomeView(c: c, studentName: studentName)
                : _chatViewport(
                    c.bg,
                    dashboard != null,
                    ListView.builder(
                      controller: _scrollCtrl,
                      clipBehavior: Clip.hardEdge,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        6,
                        16,
                        dashboard != null && _messages.isNotEmpty ? 34 : 12,
                      ),
                      physics: dashboard != null
                          ? const AlwaysScrollableScrollPhysics()
                          : null,
                      itemCount:
                          _messages.length +
                          (_thinking ? 1 : 0) +
                          (dashboard == null ? 0 : 1),
                      itemBuilder: (context, index) {
                        if (dashboard != null && index == 0) {
                          return Column(
                            children: [
                              if (student)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: DefaultTextStyle.merge(
                                    style: TextStyle(
                                      color: c.muted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    child: quota,
                                  ),
                                ),
                              dashboard(_quickActions(context)),
                            ],
                          );
                        }
                        final i = dashboard == null ? index : index - 1;
                        if (_thinking && i == _messages.length) {
                          return Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: c.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _CompanionAvatar(
                                    size: 24,
                                    c: c,
                                    isThinking: true,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'مساعدك يجهّز الإجابة…',
                                    style: TextStyle(
                                      color: c.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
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
                              showAppToast(context, 'تم نسخ النص');
                            },
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.84,
                              ),
                              margin: const EdgeInsets.symmetric(vertical: 5),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: m.isUser ? c.primary : c.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: m.isUser
                                    ? null
                                    : Border.all(color: c.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (m.imageBytes != null) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(
                                        m.imageBytes!,
                                        height: 150,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  if (m.generatedImageBytes != null) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(
                                        m.generatedImageBytes!,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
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
                                  if (!m.isUser) ...[
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        InkWell(
                                          onTap: () => _voice.speak(m.text),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.volume_up_rounded,
                                                  size: 14,
                                                  color: c.primary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'استمع',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.primary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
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
          ),

          // شريط الإدخال العائم الناعم
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_pendingImageBytes != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.primarySoft.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            _pendingImageBytes!,
                            width: 36,
                            height: 36,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'صورة جاهزة للإرسال',
                            style: TextStyle(color: c.primary, fontSize: 12.5),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () =>
                              setState(() => _pendingImageBytes = null),
                        ),
                      ],
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: c.border.withValues(alpha: 0.38)),
                    boxShadow: c.shadows,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: _showImageSourcePicker,
                        icon: Icon(
                          Icons.add_photo_alternate_outlined,
                          color: c.muted,
                          size: 21,
                        ),
                        tooltip: 'إرفاق صورة',
                      ),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          focusNode: _focus,
                          maxLines: 3,
                          minLines: 1,
                          decoration: InputDecoration(
                            hintText: dashboard == null
                                ? 'اسأل مساعدك الخاص…'
                                : 'اسأل العقل الذكي…',
                            hintStyle: TextStyle(
                              color: c.muted.withValues(alpha: 0.8),
                              fontSize: 14,
                            ),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                          ),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _ctrl,
                        builder: (_, val, __) {
                          final hasInput =
                              val.text.trim().isNotEmpty ||
                              _pendingImageBytes != null;
                          if (!hasInput) {
                            return ValueListenableBuilder<bool>(
                              valueListenable: _voice.isListening,
                              builder: (_, listening, __) => IconButton(
                                onPressed: _toggleMic,
                                tooltip: listening ? 'إيقاف' : 'تحدث بالصوت',
                                icon: Icon(
                                  listening
                                      ? Icons.stop_circle_rounded
                                      : Icons.mic_none_rounded,
                                  color: listening ? c.error : c.primary,
                                  size: 22,
                                ),
                              ),
                            );
                          }
                          return IconButton(
                            onPressed: _thinking ? null : () => _send(),
                            style: IconButton.styleFrom(
                              backgroundColor: c.primary,
                              foregroundColor: c.onPrimary,
                              minimumSize: const Size(38, 38),
                            ),
                            icon: const Icon(
                              Icons.arrow_upward_rounded,
                              size: 19,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
    final isWarning =
        block.contains('تنبيه وزاري') ||
        block.contains('فخ وزاري') ||
        block.contains('خصم الدرج');
    final isSteps =
        block.contains('خطوات الحل') ||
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
    final IconData icon = isWarning
        ? Icons.tips_and_updates_rounded
        : Icons.fact_check_rounded;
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
            style: TextStyle(fontSize: 14, color: c.text, height: 1.65),
          ),
        ],
      ),
    );
  }
}

class _CompanionWelcomeView extends StatefulWidget {
  final dynamic c;
  final String studentName;

  const _CompanionWelcomeView({required this.c, required this.studentName});

  @override
  State<_CompanionWelcomeView> createState() => _CompanionWelcomeViewState();
}

class _CompanionWelcomeViewState extends State<_CompanionWelcomeView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tapCtrl;
  int _whisperIndex = 0;

  static const List<String> _whispers = [
    'أنا رفيقك الهادئ في رحلتك نحو المئة ✨',
    'اسألني بأي مادة أو أرفق صورة لحلّك وسنراجعه معاً 📚',
    'خطوة صغيرة كل يوم تصنع فرقاً كبيراً في الامتحان 🌿',
    'اسألني أونلاين عن دراستك 🤍',
  ];

  @override
  void initState() {
    super.initState();
    _tapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _tapCtrl.dispose();
    super.dispose();
  }

  void _onTapCompanion() {
    _tapCtrl.forward(from: 0);
    setState(() {
      _whisperIndex = (_whisperIndex + 1) % _whispers.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final greeting = widget.studentName.isNotEmpty
        ? 'أهلاً ${widget.studentName}، أنا'
        : 'أهلاً بك، أنا';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: _onTapCompanion,
              child: AnimatedBuilder(
                animation: _tapCtrl,
                builder: (_, child) {
                  final bounce =
                      1.0 + math.sin(_tapCtrl.value * math.pi) * 0.08;
                  return Transform.scale(scale: bounce, child: child);
                },
                child: _CompanionAvatar(size: 136, c: c, isThinking: false),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              greeting,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'مساعدك الخاص في امتحاناتي',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: c.text,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Container(
                key: ValueKey(_whisperIndex),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.primary.withValues(alpha: 0.22)),
                ),
                child: Text(
                  _whispers[_whisperIndex],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: c.text.withValues(alpha: 0.88),
                    height: 1.6,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompanionAvatar extends StatefulWidget {
  final double size;
  final dynamic c;
  final bool isThinking;

  const _CompanionAvatar({
    required this.size,
    required this.c,
    required this.isThinking,
  });

  @override
  State<_CompanionAvatar> createState() => _CompanionAvatarState();
}

class _CompanionAvatarState extends State<_CompanionAvatar>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _blinkCtrl;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.isThinking ? 1400 : 2800),
    )..repeat(reverse: true);
    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant _CompanionAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isThinking != widget.isThinking) {
      _floatCtrl.duration = Duration(
        milliseconds: widget.isThinking ? 1400 : 2800,
      );
      _floatCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _blinkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = widget.size;
    return AnimatedBuilder(
      animation: Listenable.merge([_floatCtrl, _blinkCtrl]),
      builder: (_, __) {
        final floatDy = math.sin(_floatCtrl.value * math.pi * 2) * (s * 0.045);
        final glowScale = 0.94 + _floatCtrl.value * 0.1;
        // Blink smoothly near t = 0.88..0.95
        final bt = _blinkCtrl.value;
        final eyeOpen = (bt > 0.88 && bt < 0.95)
            ? (1.0 - math.sin(((bt - 0.88) / 0.07) * math.pi)).clamp(0.1, 1.0)
            : 1.0;

        return SizedBox(
          width: s,
          height: s,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: glowScale,
                child: Container(
                  width: s * 0.88,
                  height: s * 0.88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        c.primary.withValues(alpha: 0.28),
                        c.primary.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, floatDy),
                child: CustomPaint(
                  size: Size(s * 0.78, s * 0.78),
                  painter: _CompanionPainter(
                    primary: c.primary,
                    surface: c.surface,
                    gold: c.gold,
                    onPrimary: c.onPrimary,
                    eyeOpen: eyeOpen,
                    thinkingPhase: widget.isThinking ? _floatCtrl.value : 0.0,
                    isThinking: widget.isThinking,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CompanionPainter extends CustomPainter {
  final Color primary;
  final Color surface;
  final Color gold;
  final Color onPrimary;
  final double eyeOpen;
  final double thinkingPhase;
  final bool isThinking;

  const _CompanionPainter({
    required this.primary,
    required this.surface,
    required this.gold,
    required this.onPrimary,
    required this.eyeOpen,
    required this.thinkingPhase,
    required this.isThinking,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Soft body (rounded friendly companion)
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.1, h * 0.18, w * 0.8, h * 0.74),
      Radius.circular(w * 0.36),
    );
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primary,
          Color.lerp(primary, const Color(0xFF0A3D62), 0.35) ?? primary,
        ],
      ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, bodyPaint);

    // Subtle highlight on forehead
    final hiPaint = Paint()..color = Colors.white.withValues(alpha: 0.18);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.14, h * 0.3),
        width: w * 0.22,
        height: h * 0.09,
      ),
      hiPaint,
    );

    // Cute little graduation cap / crest
    final capPath = Path()
      ..moveTo(cx, h * 0.04)
      ..lineTo(cx + w * 0.24, h * 0.14)
      ..lineTo(cx, h * 0.23)
      ..lineTo(cx - w * 0.24, h * 0.14)
      ..close();
    canvas.drawPath(capPath, Paint()..color = gold);

    // Cap tassel
    final tasselPaint = Paint()
      ..color = gold
      ..strokeWidth = (w * 0.025).clamp(1.4, 3.0)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx + w * 0.21, h * 0.15),
      Offset(cx + w * 0.25, h * 0.26),
      tasselPaint,
    );

    // Soft face visor
    final faceRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.21, h * 0.36, w * 0.58, h * 0.36),
      Radius.circular(w * 0.2),
    );
    canvas.drawRRect(
      faceRect,
      Paint()..color = surface.withValues(alpha: 0.94),
    );

    // Friendly blinking eyes
    final eyePaint = Paint()..color = primary;
    final eyeH = (h * 0.095 * eyeOpen).clamp(1.6, h * 0.1);
    final eyeW = w * 0.075;
    final eyeY = h * 0.49;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - w * 0.13, eyeY),
          width: eyeW,
          height: eyeH,
        ),
        Radius.circular(eyeW),
      ),
      eyePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + w * 0.13, eyeY),
          width: eyeW,
          height: eyeH,
        ),
        Radius.circular(eyeW),
      ),
      eyePaint,
    );

    // Rosy cheeks
    final cheekPaint = Paint()..color = gold.withValues(alpha: 0.35);
    canvas.drawCircle(Offset(cx - w * 0.2, h * 0.57), w * 0.04, cheekPaint);
    canvas.drawCircle(Offset(cx + w * 0.2, h * 0.57), w * 0.04, cheekPaint);

    // Warm gentle smile
    final smilePaint = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.032).clamp(1.5, 3.4)
      ..strokeCap = StrokeCap.round;
    final smileRect = Rect.fromCenter(
      center: Offset(cx, h * 0.56),
      width: w * 0.16,
      height: h * 0.11,
    );
    canvas.drawArc(
      smileRect,
      0.18 * math.pi,
      0.64 * math.pi,
      false,
      smilePaint,
    );

    // Floating sparkle dot when thinking
    if (isThinking) {
      final sparkPaint = Paint()
        ..color = gold.withValues(
          alpha: 0.5 + 0.5 * math.sin(thinkingPhase * math.pi * 2),
        );
      canvas.drawCircle(Offset(w * 0.86, h * 0.24), w * 0.045, sparkPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CompanionPainter oldDelegate) {
    return oldDelegate.eyeOpen != eyeOpen ||
        oldDelegate.thinkingPhase != thinkingPhase ||
        oldDelegate.isThinking != isThinking ||
        oldDelegate.primary != primary;
  }
}
