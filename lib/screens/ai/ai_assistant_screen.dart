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
      '📚 شرح وحل سؤال',
      'اشرح لي هذه الفكرة في منهج السادس إعدادي بالعراق: '
    ),
    (
      'schedule',
      '📅 نظّم جدولي',
      'رتّب لي جدول دراسة يومي وأسبوعي لطلبة السادس إعدادي في العراق حسب أوقاتي: '
    ),
    (
      'grade',
      '✅ صحّح لي اختباري',
      'صحّح لي هذه الإجابة حسب المنهج الوزاري للسادس إعدادي وأعطني درجتي والملاحظات: '
    ),
    (
      'checkin',
      '💬 طمّنّي بعد الامتحان',
      'توّي خلصت امتحاني وسلّمته، اسألني شلون جان أدائي وطمّنّي ورتّب لي خطتي الجاية'
    ),
    (
      'motivate',
      '💪 حفّزني',
      'أعطني رسالة تحفيزية قوية ومشجعة لطالب سادس إعدادي يستعد للامتحان الوزاري'
    ),
    (
      'problem',
      '🛠️ مشكلة تقنية',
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
            'أهلاً بك${name.isNotEmpty ? " يا بطل $name" : ""}! 🇮🇶🎓\nأنا مساعدك الذكي المخصص لمنهج **السادس إعدادي في العراق**.\n\nأستطيع مساعدتك في:\n• شرح المواد وحل المسائل (بالنص أو بتصوير الورقة 📷)\n• ترتيب جدول دراسة ومراجعة وزارية\n• تصحيح اختباراتك التدريبية وإعطائك الدرجة\n• التحفيز وحل مشكلاتك الدراسية والتقنية',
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
              Text('🎓 مساعد السادس إعدادي (العراق)',
                  style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: c.text)),
              TextButton.icon(
                onPressed: () {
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
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _quickModes.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final m = _quickModes[i];
              final selected = _activeMode == m.$1;
              return ChoiceChip(
                label: Text(m.$2, style: const TextStyle(fontSize: 12)),
                selected: selected,
                onSelected: (_) {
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
              );
            },
          ),
        ),
        const SizedBox(height: 6),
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
                      maxWidth: MediaQuery.of(context).size.width *
                          (m.schedule != null ? 0.92 : 0.82),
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
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(m.imageBytes!,
                                height: 150, fit: BoxFit.cover),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          m.text,
                          style: TextStyle(
                            color: m.isUser ? c.onPrimary : c.text,
                            height: 1.5,
                          ),
                        ),
                        if (m.schedule != null) ...[
                          const SizedBox(height: 10),
                          ScheduleImageCard(schedule: m.schedule!),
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
                    tooltip: 'إرفاق صورة سؤال أو اختبار للتصحيح',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLines: 3,
                      minLines: 1,
                      decoration: const InputDecoration(
                        hintText: 'اسأل في منهج السادس أو أرفق صورة للتصحيح…',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 6),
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
