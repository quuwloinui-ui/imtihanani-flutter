import '../../core/l10n/app_strings.dart';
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
import '../../providers/student_exams_provider.dart';
import '../../widgets/status_tag.dart';
import '../../core/utils/app_log.dart';
import 'widgets/schedule_image_card.dart';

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

  static const _quickModes = [
    (
      'study',
      '📚 شرح وحل',
      'اشرح لي هذه الفكرة في منهج السادس إعدادي بالعراق: '
    ),
    (
      'schedule',
      '📅 نظّم جدولي',
      'رتّب لي جدول دراسة يومي وأسبوعي لطلبة السادس إعدادي في العراق حسب أوقاتي: '
    ),
    (
      'grade',
      '✅ صحّح لي',
      'صحّح لي هذه الإجابة حسب المنهج الوزاري للسادس إعدادي وأعطني درجتي والملاحظات: '
    ),
    (
      'checkin',
      '💬 طمّنّي',
      'توّي خلصت امتحاني وسلّمته، اسألني شلون جان أدائي وطمّنّي ورتّب لي خطتي الجاية'
    ),
    (
      'motivate',
      '💪 حفّزني',
      'أعطني رسالة تحفيزية قوية ومشجعة لطالب سادس إعدادي يستعد للامتحان الوزاري'
    ),
    (
      'problem',
      '🛠️ مساعدة',
      'أواجه مشكلة في استخدام المنصة أو رفع الإجابة، ساعدني في حلها'
    ),
  ];

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final name = auth.user?.name ?? '';
    if (auth.user?.role == 'student') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<StudentExamsProvider>().load(auth);
      });
    }
    _messages.add(
      AiChatMessage(
        text:
            'أهلاً بك${name.isNotEmpty ? " يا بطل $name" : ""}! 🇮🇶🎓\nأنا مساعدك الذكي المخصص لمنهج السادس إعدادي في العراق.\n\nأستطيع مساعدتك في:\n• شرح المواد وحل المسائل (بالنص أو بتصوير الورقة 📷)\n• تصميم جدول دراسة ومراجعة كصورة احترافية 📅\n• تصحيح اختباراتك التدريبية وإعطائك الدرجة ✅\n• التحفيز والمتابعة بعد الامتحانات',
        isUser: false,
        at: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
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
    Map<String, dynamic>? schedule;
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
      });
      reply = (res['reply'] ?? '').toString().trim();
      final rawSched = res['schedule'];
      if (rawSched is Map) {
        schedule = Map<String, dynamic>.from(rawSched);
      }
      if (reply.isEmpty) reply = _localFallback(text, mode);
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
        schedule: schedule,
      ));
      _thinking = false;
    });
    _scrollToBottom();
  }

  String _localFallback(String q, String mode) {
    if (mode == 'motivate' ||
        q.contains('حفز') ||
        q.contains('تعب') ||
        q.contains('خوف')) {
      return 'أنت بطل يا طالب السادس! 💪✨\nتعب اليوم هو راحة وفرحة يوم النتائج بإذن الله. لا تقارن نفسك بأحد، ركّز فقط على إنجاز صفحة واحدة أو فصل واحد اليوم، والخطوات الصغيرة المتواصلة هي التي تصنع المعدلات العالية. استعن بالله وابدأ الآن!';
    }
    if (mode == 'schedule' || q.contains('جدول')) {
      return 'نموذج جدول مقترح للسادس إعدادي (العراق) 📅:\n• 6:00 – 8:00 ص: مادة حفظية/مركّزة (أحياء أو أدب/إنكليزي)\n• 9:00 – 12:00 ظ: مادة علمية (رياضيات أو كيمياء/فيزياء)\n• استراحة وغداء (12:00 – 2:30)\n• 2:30 – 5:00 م: حل وزاريات ومسائل المادة العلمية الثانية\n• 6:30 – 8:30 م: مراجعة ما دُرِس اليوم + قراءة إسلامية/قواعد\n• 9:00 م: نوم مبكر لاستعادة التركيز.';
    }
    if (mode == 'grade' || q.contains('صحح')) {
      return 'لتصحيح اختبارك آلياً وإعطائك الدرجة الوزارية والتفصيل، اكتب إجابتك أو صوّر الورقة 📷 وتأكد من الاتصال بالإنترنت.';
    }
    if (q.contains('تسليم') || q.contains('رفع') || q.contains('مشكلة')) {
      return 'لحل مشاكل التسليم:\n1. تأكد من فتح الامتحان عندما يكون «مفتوح الآن».\n2. استخدم «+ من المعرض» أو «📸 الكاميرا» لرفع كل صفحة.\n3. إن تعثرت صورة اضغط «إعادة»، ثم «إنهاء التسليم» بعد اكتمال العدّاد.';
    }
    return 'تعذّر الاتصال بالخادم حالياً، حاول مرة أخرى بعد لحظات.';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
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
                  const Text('😅', style: TextStyle(fontSize: 52)),
                  const SizedBox(height: 12),
                  Text(
                    'خلص امتحان وتعال 😅',
                    style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: c.text),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يُمنع استخدام المساعد الذكي أثناء وجود امتحان مفتوح لم تسلّمه بعد.\n'
                    'بمجرد أن تنتهي من تسليم امتحانك سأكون جاهزاً فوراً لعمل جدول ذكي وطمأنتك ومساعدتك!',
                    style:
                        TextStyle(fontSize: 13.5, color: c.muted, height: 1.55),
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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome_rounded,
                        size: 15, color: c.primary),
                    const SizedBox(width: 6),
                    Text(
                      'مساعد السادس إعدادي',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  setState(() {
                    _messages.removeRange(1, _messages.length);
                  });
                },
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh_rounded, size: 15, color: c.muted),
                      const SizedBox(width: 4),
                      Text(
                        'محادثة جديدة',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _quickModes.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final m = _quickModes[i];
              final selected = _activeMode == m.$1;
              return GestureDetector(
                onTap: () {
                  setState(() => _activeMode = m.$1);
                  if (m.$1 == 'motivate' || m.$1 == 'problem') {
                    _send(m.$3, m.$1);
                  } else {
                    _ctrl.text = m.$3;
                    _ctrl.selection = TextSelection.fromPosition(
                      TextPosition(offset: _ctrl.text.length),
                    );
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? c.primarySoft : c.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: selected ? c.primary.withValues(alpha: 0.45) : c.border,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    m.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? c.primary : c.muted,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            itemCount: _messages.length + (_thinking ? 1 : 0),
            itemBuilder: (context, i) {
              if (_thinking && i == _messages.length) {
                return Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('يفكّر المساعد…',
                            style: TextStyle(color: c.muted, fontSize: 13)),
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
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width *
                        (m.schedule != null ? 0.92 : 0.84),
                  ),
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: m.isUser
                      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
                      : const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: m.isUser ? c.primary : c.surface,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(m.isUser ? 18 : 6),
                      bottomRight: Radius.circular(m.isUser ? 6 : 18),
                    ),
                    border: m.isUser ? null : Border.all(color: c.border),
                    boxShadow: m.isUser
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!m.isUser) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.auto_awesome_rounded,
                                    size: 13, color: c.primary),
                                const SizedBox(width: 5),
                                Text(
                                  'المساعد الذكي',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: c.primary,
                                  ),
                                ),
                              ],
                            ),
                            InkWell(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: m.text));
                                showAppToast(context, 'تم نسخ الرد');
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(Icons.copy_rounded,
                                    size: 14, color: c.muted),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (m.imageBytes != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(m.imageBytes!,
                              height: 150, fit: BoxFit.cover),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        m.text,
                        style: TextStyle(
                          color: m.isUser ? c.onPrimary : c.text,
                          fontSize: 13.8,
                          height: 1.6,
                        ),
                      ),
                      if (m.schedule != null) ...[
                        const SizedBox(height: 12),
                        ScheduleImageCard(schedule: m.schedule!),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          color: c.bg,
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
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(_pendingImageBytes!,
                            width: 36, height: 36, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('صورة جاهزة للإرسال',
                            style: TextStyle(
                                color: c.primary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600)),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded,
                            size: 18, color: c.primary),
                        onPressed: () =>
                            setState(() => _pendingImageBytes = null),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: c.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _pickImage,
                      icon: Icon(Icons.add_photo_alternate_outlined,
                          color: c.muted, size: 22),
                      tooltip: 'إرفاق صورة سؤال أو اختبار للتصحيح',
                    ),
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        maxLines: 4,
                        minLines: 1,
                        decoration: InputDecoration(
                          hintText: 'اسأل في منهج السادس…',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 10),
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Material(
                      color: _thinking ? c.muted : c.primary,
                      borderRadius: BorderRadius.circular(99),
                      child: InkWell(
                        onTap: _thinking ? null : () => _send(),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.arrow_upward_rounded,
                            color: c.onPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
