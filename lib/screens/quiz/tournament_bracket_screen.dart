import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/status_tag.dart';

class TournamentBracketScreen extends StatefulWidget {
  const TournamentBracketScreen({super.key, this.initialTournamentId});

  final String? initialTournamentId;

  @override
  State<TournamentBracketScreen> createState() =>
      _TournamentBracketScreenState();
}

class _TournamentBracketScreenState extends State<TournamentBracketScreen> {
  Map<String, dynamic>? _tournament;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  final _teamNameCtrl = TextEditingController();
  final _teamCodeCtrl = TextEditingController();
  final _manageStudentCodeCtrl = TextEditingController();
  final _manageTeamIdCtrl = TextEditingController();
  final Map<String, dynamic> _answers = {};
  final GlobalKey _posterKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load(id: widget.initialTournamentId);
  }

  @override
  void dispose() {
    _teamNameCtrl.dispose();
    _teamCodeCtrl.dispose();
    _manageStudentCodeCtrl.dispose();
    _manageTeamIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({String? id}) async {
    setState(() => _loading = true);
    try {
      final res = await QuizRepository.instance.activeTournament(id: id);
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>?;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _register({bool joinByCode = false}) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final prov = context.read<AuthProvider>().user?.prov ?? '';
      final res = await QuizRepository.instance.registerTournament({
        'tournamentId': trn['id'],
        if (joinByCode) 'teamCode': _teamCodeCtrl.text.trim(),
        if (!joinByCode && _teamNameCtrl.text.trim().isNotEmpty)
          'teamName': _teamNameCtrl.text.trim(),
        if (prov.isNotEmpty) 'prov': prov,
      });
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تسجيلك في البطولة بنجاح! 🏆');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _toggleReady(bool nextReady) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .readyTournament(trn['id'].toString(), ready: nextReady);
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(
          context, nextReady ? 'أنت مستعد الآن للبدء! ✅' : 'تم إلغاء الاستعداد');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _renameTeamDialog(String currentName) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    final ctrl = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسمية الفريق (صلاحية القائد)'),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(hintText: 'أدخل اسم الفريق الجديد'),
            maxLength: 50,
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                child: const Text('حفظ')),
          ],
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 400), ctrl.dispose);
    if (newName == null || newName.length < 2) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .renameTournamentTeam(trn['id'].toString(), newName);
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تحديث اسم الفريق بنجاح ✏️');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _startTournamentAsOwner(String stage, int durationMins) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.startTournament({
        'tournamentId': trn['id'],
        'stage': stage,
        'durationMins': durationMins,
        'notify': true,
      });
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم بدء البطولة وإرسال إشعار للجميع! 🔥');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _scheduleStage(String stage, int delayMins, int durationMins) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final startsAt =
          DateTime.now().millisecondsSinceEpoch + delayMins * 60000;
      final res = await QuizRepository.instance.scheduleTournamentStage({
        'tournamentId': trn['id'],
        'stage': stage,
        'startsAt': startsAt,
        'durationMins': durationMins,
        'notify': true,
      });
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تحديد موعد وتفعيل الدور بنجاح! 📅');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openCustomScheduleDialog(String stage) async {
    final delayCtrl = TextEditingController(text: '0');
    final durCtrl = TextEditingController(text: '15');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('تحديد توقيت ${_stageTitle(stage)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: delayCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'يبدأ بعد (بالدقائق، 0 = الآن)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: durCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'مدة الدور (بالدقائق)'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('تفعيل')),
          ],
        ),
      ),
    );
    final delay = int.tryParse(delayCtrl.text.trim()) ?? 0;
    final dur = int.tryParse(durCtrl.text.trim()) ?? 15;
    Future.delayed(const Duration(milliseconds: 400), () {
      delayCtrl.dispose();
      durCtrl.dispose();
    });
    if (ok == true) {
      await _scheduleStage(stage, delay.clamp(0, 1440), dur.clamp(5, 180));
    }
  }

  Future<void> _manageMember(String action) async {
    final trn = _tournament;
    final code = _manageStudentCodeCtrl.text.trim();
    if (trn == null || code.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.manageTournamentMembers({
        'tournamentId': trn['id'],
        'action': action,
        'studentCode': code,
        if (_manageTeamIdCtrl.text.trim().isNotEmpty)
          'teamId': _manageTeamIdCtrl.text.trim(),
      });
      if (!mounted) return;
      _manageStudentCodeCtrl.clear();
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(
          context, action == 'add' ? 'تمت إضافة العضو بنجاح ✅' : 'تمت إزالة العضو');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _eliminateRandomTeam() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.eliminateTournamentTeam({
        'tournamentId': trn['id'],
        'random': true,
        'reason': 'إقصاء عشوائي',
      });
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم إقصاء فريق عشوائياً وشطبه من الشجرة 🎲');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _useWildcard() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .wildcardTournament(trn['id'].toString());
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context,
          'بطاقة الإنقاذ: عودة فريق ${res['revivedTeamName'] ?? ''} للبطولة! 🃏');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _substituteDialog() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    final subCtrl = TextEditingController();
    final repCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('نظام التبديل الاحتياطي (القائد)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subCtrl,
                decoration: const InputDecoration(
                    labelText: 'كود اللاعب الاحتياطي الجديد'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: repCtrl,
                decoration: const InputDecoration(
                    labelText: 'كود العضو المستبدل (اتركه فارغاً لإضافته كاحتياط)'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('تأكيد التبديل')),
          ],
        ),
      ),
    );
    final subCode = subCtrl.text.trim();
    final repCode = repCtrl.text.trim();
    Future.delayed(const Duration(milliseconds: 400), () {
      subCtrl.dispose();
      repCtrl.dispose();
    });
    if (ok != true || subCode.isEmpty) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.substituteTournamentMember(
        trn['id'].toString(),
        subCode,
        replaceCode: repCode.isNotEmpty ? repCode : null,
      );
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تحديث قائمة الاحتياط والتبديل بنجاح 🔄');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _shareVictoryPoster(String shareText) async {
    try {
      final boundary =
          _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        await Share.share(shareText);
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        await Share.share(shareText);
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File(
          '${dir.path}/imtihanani_victory_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path)], text: shareText);
    } catch (e) {
      if (mounted) {
        showAppToast(context, 'تعذر مشاركة الصورة، تم نسخ النص بدلاً منها');
        await Clipboard.setData(ClipboardData(text: shareText));
      }
    }
  }

  Future<void> _copyVictoryText(String shareText) async {
    await Clipboard.setData(ClipboardData(text: shareText));
    if (mounted) showAppToast(context, 'تم نسخ نص بوستر المجد 📋');
  }

  Future<void> _openTrapPicker() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .tournamentTrapCandidates(trn['id'].toString());
      if (!mounted) return;
      setState(() => _busy = false);
      final list = (res['candidates'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ??
          const [];
      if (list.isEmpty) {
        showAppToast(context, 'لا توجد أسئلة متاحة في بنك المنهج حالياً',
            isError: true);
        return;
      }
      final pickedId = await showDialog<String>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('اختر سؤال فخ من المنهج للخصم 🪤'),
            content: SizedBox(
              width: double.maxFinite,
              height: 340,
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 12),
                itemBuilder: (_, i) {
                  final q = list[i];
                  return ListTile(
                    title: Text((q['t'] ?? '').toString(),
                        maxLines: 3, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '${q['subject'] ?? 'وزاري'} ${q['ch'] != null && q['ch'].toString().isNotEmpty ? '· ${q['ch']}' : ''}'),
                    onTap: () => Navigator.pop(ctx, q['id'].toString()),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إلغاء')),
            ],
          ),
        ),
      );
      if (pickedId == null || pickedId.isEmpty) return;
      setState(() => _busy = true);
      final setRes = await QuizRepository.instance
          .setTournamentTrap(trn['id'].toString(), pickedId);
      if (!mounted) return;
      setState(() {
        _tournament =
            setRes['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم زرع الفخ المنهجي لخصمك بنجاح! 🪤');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _cheerTeam(String teamId, {String? matchId}) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.cheerTournamentTeam(
        trn['id'].toString(),
        teamId,
        matchId: matchId,
      );
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم إرسال تشجيعك للفريق! 🔥');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _runGovDraw() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .govDrawTournament(trn['id'].toString());
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تمت قرعة نهائيات العراق بنجاح! 🇮🇶🎲');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openCreateTournamentDialog() async {
    if (_busy) return;
    const subjects = [
      'شامل وزاري',
      'الفيزياء',
      'الكيمياء',
      'الأحياء',
      'الرياضيات',
      'اللغة العربية',
      'اللغة الإنكليزية',
      'التربية الإسلامية',
    ];
    String pickedSubject = subjects[0];
    String pickedMode = 'duo';
    String pickedScope = 'national';
    int pickedQCount = 15;
    final titleCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إنشاء بطولة جديدة 🏆'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                        labelText: 'عنوان البطولة (اختياري)'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: pickedSubject,
                    decoration:
                        const InputDecoration(labelText: 'المادة المتنافس بها'),
                    items: subjects
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => pickedSubject = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: pickedMode,
                    decoration: const InputDecoration(labelText: 'نظام الفرق'),
                    items: const [
                      DropdownMenuItem(value: 'solo', child: Text('فردي (1 لاعب)')),
                      DropdownMenuItem(value: 'duo', child: Text('ثنائي (2 لاعبين)')),
                      DropdownMenuItem(value: 'squad', child: Text('رباعي (4 لاعبين)')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDlg(() => pickedMode = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: pickedScope,
                    decoration: const InputDecoration(labelText: 'نطاق البطولة'),
                    items: const [
                      DropdownMenuItem(
                          value: 'national', child: Text('على مستوى الدولة')),
                      DropdownMenuItem(
                          value: 'governorate',
                          child: Text('باتل المحافظات 🇮🇶 (تأهل + قرعة)')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDlg(() => pickedScope = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: pickedQCount,
                    decoration: const InputDecoration(
                        labelText: 'عدد الأسئلة (+ 1 فخ منهجي)'),
                    items: const [5, 10, 15, 20, 25, 30]
                        .map((n) => DropdownMenuItem(
                            value: n, child: Text('$n سؤال (+ 1 فخ)')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => pickedQCount = v);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('إلغاء')),
              ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('إنشاء البطولة')),
            ],
          ),
        ),
      ),
    );
    final customTitle = titleCtrl.text.trim();
    titleCtrl.dispose();
    if (ok == true) {
      await _createQuickTournament(
        pickedMode,
        scope: pickedScope,
        subject: pickedSubject,
        questionsPerRound: pickedQCount,
        title: customTitle.isNotEmpty ? customTitle : null,
      );
    }
  }

  Future<void> _createQuickTournament(String mode,
      {String scope = 'national',
      int qualifiersPerGov = 1,
      String subject = 'شامل وزاري',
      int questionsPerRound = 15,
      String? title}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final prefix = scope == 'governorate' ? 'باتل المحافظات: ' : '';
      final res = await QuizRepository.instance.createTournament({
        'mode': mode,
        'scope': scope,
        'qualifiersPerGov': qualifiersPerGov,
        'title': title ??
            (prefix +
                (mode == 'squad'
                    ? 'بطولة النخبة الرباعية ($subject)'
                    : mode == 'duo'
                        ? 'بطولة الثنائي ($subject)'
                        : 'البطولة الفردية ($subject)')),
        'subject': subject,
        'questionsPerRound': questionsPerRound,
        'maxTeams': 32,
      });
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>?;
        _busy = false;
      });
      showAppToast(context, 'تم إنشاء البطولة بنجاح! 🔥');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _submitMatch() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.submitTournamentMatch(
        trn['id'].toString(),
        _answers,
      );
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تسليم نتيجة فريقك: ${res['score']} نقطة ✅');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  String _stageTitle(String stage) => switch (stage) {
        'registration' => 'التسجيل وتكوين الفرق',
        'groups' => 'دور المجموعات',
        'round32' => 'دور الـ 32',
        'round16' => 'دور الـ 16',
        'quarter' => 'ربع النهائي',
        'semi' => 'نصف النهائي',
        'final' => 'النهائي الكبير',
        'finished' => 'انتهت البطولة',
        _ => stage,
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.watch<ThemeProvider>().colors(context);
    final auth = context.watch<AuthProvider>();
    final role = auth.user?.role ?? 'student';
    final isManager = AppConstants.isManager(role);
    final isOwner = role == 'owner';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.surface,
          elevation: 0,
          title: Text(
            'مخطط البطولات الكبرى',
            style: TextStyle(
                color: colors.text, fontWeight: FontWeight.w800, fontSize: 17),
          ),
          iconTheme: IconThemeData(color: colors.text),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _load(id: _tournament?['id']?.toString()),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _tournament == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: TextStyle(color: colors.muted)),
                        const SizedBox(height: 12),
                        ElevatedButton(
                            onPressed: () => _load(),
                            child: const Text('إعادة المحاولة')),
                      ],
                    ),
                  )
                : _tournament == null
                    ? _buildEmptyState(colors, isManager)
                    : _buildBody(colors, isManager, isOwner),
      ),
    );
  }

  Widget _buildEmptyState(AppThemeColors colors, bool isManager) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.account_tree_outlined, size: 48, color: colors.primary),
            const SizedBox(height: 12),
            Text('لا توجد بطولة نشطة حالياً',
                style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
            const SizedBox(height: 6),
            Text(
              'عندما ينظم المالك أو المدير بطولة ستظهر شجرة المنافسة هنا لجميع الطلاب للمشاركة أو المشاهدة المباشرة.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted, fontSize: 13),
            ),
            if (isManager) ...[
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _openCreateTournamentDialog,
                icon: const Icon(Icons.add_circle_outline_rounded),
                label: const Text('إنشاء بطولة مخصّصة (تحديد المادة والنوع)'),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton(
                      onPressed: () => _createQuickTournament('solo'),
                      child: const Text('على مستوى الدولة (فردي)')),
                  ElevatedButton(
                      onPressed: () => _createQuickTournament('duo'),
                      child: const Text('على مستوى الدولة (ثنائي)')),
                  ElevatedButton(
                      onPressed: () => _createQuickTournament('squad'),
                      child: const Text('على مستوى الدولة (رباعي)')),
                  OutlinedButton(
                      onPressed: () => _createQuickTournament('duo',
                          scope: 'governorate', qualifiersPerGov: 1),
                      child: const Text('باتل المحافظات 🇮🇶 (ثنائي)')),
                  OutlinedButton(
                      onPressed: () => _createQuickTournament('squad',
                          scope: 'governorate', qualifiersPerGov: 1),
                      child: const Text('باتل المحافظات 🇮🇶 (رباعي)')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody(AppThemeColors colors, bool isManager, bool isOwner) {
    final trn = _tournament!;
    final stage = (trn['stage'] ?? 'registration').toString();
    final scope = (trn['scope'] ?? 'national').toString();
    final scopeLabel = (trn['scopeLabel'] ?? 'على مستوى الدولة').toString();
    final drawLog =
        (trn['drawLog'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final modeLabel = (trn['modeLabel'] ?? 'فردي').toString();
    final teamSize = (trn['teamSize'] as num?)?.toInt() ?? 1;
    final myTeam = trn['myTeam'] as Map<String, dynamic>?;
    final nextOpp = trn['myNextOpponent'] as Map<String, dynamic>?;
    final schedule =
        (trn['stageSchedule'] as Map?)?.cast<String, dynamic>() ?? const {};
    final bracket =
        (trn['bracket'] as Map?)?.cast<String, dynamic>() ?? const {};
    final groups =
        (trn['groups'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final allTeams =
        (trn['allTeams'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final questions =
        (trn['questions'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final champion = trn['champion'] as Map<String, dynamic>?;
    final summary = trn['summary'] as Map<String, dynamic>?;
    final victoryCard = trn['victoryCard'] as Map<String, dynamic>?;
    final roundMvps = (trn['roundMvps'] as Map?)?.cast<String, dynamic>() ?? const {};
    final stageMvp = roundMvps[stage] as Map<String, dynamic>?;
    final isSpectator = trn['isSpectator'] == true;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // بطاقة رأس البطولة (متاحة للمشاهدة المباشرة للجميع)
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
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.primarySoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text('$modeLabel · $scopeLabel',
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5)),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.bg,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                        isSpectator
                            ? 'وضع المشاهدة المباشرة 👀'
                            : 'المشاهدة مفتوحة للجميع 👀',
                        style: TextStyle(
                            color: colors.muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 11)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text((trn['title'] ?? '').toString(),
                  style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w800,
                      fontSize: 17)),
              const SizedBox(height: 4),
              Text(
                'المادة: ${trn['subject'] ?? 'شامل وزاري'} · الدور الحالي: ${_stageTitle(stage)}',
                style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                'الأسئلة: ${trn['questionsPerRound'] ?? 15} (+ 1 فخ) · الفرق: ${trn['teamCount'] ?? 0}/${trn['maxTeams'] ?? 32} · المتبقون: ${trn['aliveTeamCount'] ?? 0}',
                style: TextStyle(color: colors.muted, fontSize: 12.5),
              ),
              if (champion != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.emoji_events_rounded, color: colors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            'البطل المتوّج: ${champion['name']} (${champion['prov']})',
                            style: TextStyle(
                                color: colors.text,
                                fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
              ],
              if (stageMvp != null) ...[
                const SizedBox(height: 8),
                Text(
                  '⭐ نجم الجولة: ${stageMvp['name']} (${stageMvp['teamName']}) · ${stageMvp['score']} نقطة',
                  style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (victoryCard != null) ...[
          _buildVictoryPosterCard(colors, victoryCard),
          const SizedBox(height: 12),
        ],
        if (summary != null) ...[
          _buildSummaryCard(colors, summary),
          const SizedBox(height: 12),
        ],

        // بطاقة توقيت الأدوار
        _buildStageScheduleCard(colors, schedule, stage),
        const SizedBox(height: 12),

        // بطاقة فريقي + القائد + الاستعداد + الغياب
        if (myTeam != null)
          _buildMyTeamCard(colors, myTeam, nextOpp, stage)
        else if (stage == 'registration')
          _buildRegistrationCard(colors, teamSize),

        // شجرة البطولة الإقصائية الموسّعة لجميع المشاركين
        _buildBracketTree(colors, bracket),
        const SizedBox(height: 12),

        if (drawLog.isNotEmpty) ...[
          _buildDrawLogCard(colors, drawLog),
          const SizedBox(height: 12),
        ],

        // دور المجموعات إن وُجد
        if (groups.isNotEmpty) ...[
          _buildGroupsCard(colors, groups),
          const SizedBox(height: 12),
        ],

        // قائمة جميع المشاركين والفرق
        if (allTeams.isNotEmpty) ...[
          _buildAllParticipantsCard(colors, allTeams, isManager),
          const SizedBox(height: 12),
        ],

        // أسئلة المباراة النشطة للفريق المشارك غير المقصى
        if (myTeam != null &&
            myTeam['eliminated'] != true &&
            questions.isNotEmpty) ...[
          _buildMatchQuestions(colors, questions),
          const SizedBox(height: 12),
        ],

        // لوحة تحكم المالك والمدير
        if (isManager) _buildManagerControls(colors, stage, isOwner, scope),
      ],
    );
  }

  Widget _buildVictoryPosterCard(
      AppThemeColors colors, Map<String, dynamic> card) {
    final isChamp = card['isChampion'] == true;
    final members =
        (card['members'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final shareText = (card['shareText'] ?? '').toString();
    return Column(
      children: [
        RepaintBoundary(
          key: _posterKey,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF062C22), Color(0xFF0E4D3B), Color(0xFF1A2332)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: isChamp
                      ? const Color(0xFFF5B942)
                      : const Color(0xFF34D399),
                  width: 1.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isChamp
                          ? Icons.emoji_events_rounded
                          : Icons.military_tech_rounded,
                      color: const Color(0xFFF5B942),
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isChamp ? 'بطل البطولة المتوّج 🏆' : 'بوستر المجد ⚔️',
                        style: const TextStyle(
                          color: Color(0xFFF5B942),
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        (card['scopeLabel'] ?? '').toString(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '${card['teamName']} · ${card['prov']}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  (card['headline'] ?? '').toString(),
                  style: const TextStyle(
                    color: Color(0xFFD1FAE5),
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: members
                      .map((m) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${m['name']}${(m['dream'] ?? '').toString().isNotEmpty ? ' · ${m['dream']}' : ''}',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11.5),
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '🎯 الطريق إلى ${card['dreamHighlight'] ?? 'التفوق'}',
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    Text(
                      'أقصى ${card['winsCount'] ?? 0} منافس',
                      style: const TextStyle(
                        color: Color(0xFF6EE7B7),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _shareVictoryPoster(shareText),
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('مشاركة البوستر للستوري 📸'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => _copyVictoryText(shareText),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('نسخ'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
      AppThemeColors colors, Map<String, dynamic> summary) {
    final champ = summary['champion'] as Map<String, dynamic>?;
    final runner = summary['runnerUp'] as Map<String, dynamic>?;
    final topGov = summary['topGovernorate'] as Map<String, dynamic>?;
    final topMvp = summary['topMvp'] as Map<String, dynamic>?;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.workspace_premium_rounded, color: colors.warning),
              const SizedBox(width: 8),
              Text('ملخص البطولة النهائي 🏅',
                  style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w800,
                      fontSize: 15)),
            ],
          ),
          const SizedBox(height: 10),
          if (champ != null)
            Text('🏆 البطل: ${champ['name']} (${champ['prov']})',
                style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13)),
          if (runner != null)
            Text('🥈 الوصيف: ${runner['name']} (${runner['prov']})',
                style: TextStyle(color: colors.muted, fontSize: 12.5)),
          if (topGov != null)
            Text(
                '🏛️ المحافظة المتصدرة: ${topGov['prov']} (${topGov['points']} نقطة)',
                style: TextStyle(color: colors.primary, fontSize: 12.5)),
          if (topMvp != null)
            Text(
                '⭐ نجم البطولة: ${topMvp['name']} (${topMvp['score']} نقطة)',
                style: TextStyle(color: colors.text, fontSize: 12.5)),
          const SizedBox(height: 4),
          Text(
            'الفرق المشاركة: ${summary['totalTeams'] ?? 0} · إجمالي التشجيعات: 🔥 ${summary['totalCheers'] ?? 0}',
            style: TextStyle(color: colors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildMyTeamCard(AppThemeColors colors, Map<String, dynamic> myTeam,
      Map<String, dynamic>? nextOpp, String stage) {
    final eliminated = myTeam['eliminated'] == true;
    final isCaptain = myTeam['isCaptain'] == true;
    final myReady = myTeam['myReady'] == true;
    final members =
        (myTeam['members'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: eliminated
                ? colors.danger
                : colors.primary.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  eliminated
                      ? 'فريقك: ${myTeam['name']} (تم شطبه: ${myTeam['defeatedBy']})'
                      : 'فريقك: ${myTeam['name']} · الكود: ${myTeam['code']}',
                  style: TextStyle(
                    color: eliminated ? colors.danger : colors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    decoration: eliminated ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              if (isCaptain && !eliminated) ...[
                IconButton(
                  tooltip: 'تسمية الفريق (القائد)',
                  icon: Icon(Icons.edit_rounded, color: colors.primary, size: 20),
                  onPressed: _busy
                      ? null
                      : () => _renameTeamDialog((myTeam['name'] ?? '').toString()),
                ),
                if (stage == 'registration' || stage == 'groups')
                  IconButton(
                    tooltip: 'إضافة / تبديل لاعب احتياطي',
                    icon: Icon(Icons.swap_horiz_rounded, color: colors.primary, size: 20),
                    onPressed: _busy ? null : _substituteDialog,
                  ),
              ],
            ],
          ),
          if (nextOpp != null && !eliminated) ...[
            const SizedBox(height: 4),
            Text('خصمك القادم: ${nextOpp['name']} (${nextOpp['prov']}) ⚔️',
                style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: members.map((m) {
              final cap = m['isCaptain'] == true;
              final ready = m['ready'] == true;
              return Chip(
                avatar: Icon(
                  cap ? Icons.workspace_premium_rounded : Icons.person_outline,
                  size: 16,
                  color: cap ? colors.warning : colors.muted,
                ),
                label: Text(
                  '${m['name']} ${ready ? '✅' : '⏳'}',
                  style: const TextStyle(fontSize: 12),
                ),
              );
            }).toList(),
          ),
          if (!eliminated &&
              ['round32', 'round16', 'quarter', 'semi', 'final'].contains(stage) &&
              myTeam['hasSetTrap'] != true) ...[
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _busy ? null : _openTrapPicker,
              icon: const Icon(Icons.bolt_rounded, size: 18),
              label: const Text('زرع سؤال فخ من المنهج للخصم 🪤'),
            ),
          ],
          if (!eliminated && stage == 'registration') ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _toggleReady(!myReady),
                    icon: Icon(
                        myReady
                            ? Icons.check_circle_rounded
                            : Icons.hourglass_bottom_rounded,
                        size: 18),
                    label: Text(
                        myReady ? 'مستعد للبدء ✅ (اضغط للإلغاء)' : 'تأكيد الاستعداد قبل البدء'),
                  ),
                ),
              ],
            ),
          ],
          if (!eliminated && members.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'ملاحظة: إذا غاب أحد أعضاء الفريق عن الجولة يلعب الفريق بدونه، والنتيجة تسري على الفريق كاملاً.',
                style: TextStyle(color: colors.muted, fontSize: 11.5),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStageScheduleCard(
      AppThemeColors colors, Map<String, dynamic> schedule, String activeStage) {
    final stages = [
      ('groups', 'المجموعات'),
      ('round32', 'دور الـ 32'),
      ('round16', 'دور الـ 16'),
      ('quarter', 'ربع النهائي'),
      ('semi', 'نصف النهائي'),
      ('final', 'النهائي'),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('توقيتات الأدوار',
              style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: stages.map((s) {
              final info =
                  (schedule[s.$1] as Map?)?.cast<String, dynamic>() ?? const {};
              final st = (info['status'] ?? 'pending').toString();
              final dur = info['durationMins'] ?? 15;
              final isCur = activeStage == s.$1;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: isCur ? colors.primarySoft : colors.bg,
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: isCur ? colors.primary : colors.border),
                ),
                child: Text(
                  st == 'pending'
                      ? '${s.$2}: بانتظار الموعد'
                      : st == 'completed'
                          ? '${s.$2}: مكتمل ✓'
                          : '${s.$2}: نشط ($dur د)',
                  style: TextStyle(
                    color: isCur ? colors.primary : colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRegistrationCard(AppThemeColors colors, int teamSize) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
            teamSize == 1
                ? 'سجّل مقعدك في البطولة الفردية'
                : 'أنشئ فريقاً ($teamSize لاعبين) بصفتك قائداً أو انضم بكود',
            style: TextStyle(
                color: colors.text,
                fontWeight: FontWeight.w800,
                fontSize: 14.5),
          ),
          const SizedBox(height: 10),
          if (teamSize > 1) ...[
            TextField(
              controller: _teamNameCtrl,
              decoration: const InputDecoration(
                  hintText: 'اسم فريقك الجديد (مثلاً: أطباء كركوك)'),
            ),
            const SizedBox(height: 8),
          ],
          ElevatedButton(
            onPressed: _busy ? null : () => _register(joinByCode: false),
            child: Text(
                teamSize == 1 ? 'تسجيل الآن' : 'إنشاء فريق وتوليد كود'),
          ),
          if (teamSize > 1) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _teamCodeCtrl,
                    decoration: const InputDecoration(
                        hintText: 'أو أدخل كود فريق صديقك'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _busy ? null : () => _register(joinByCode: true),
                  child: const Text('انضمام'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBracketTree(
      AppThemeColors colors, Map<String, dynamic> bracket) {
    final r32 =
        (bracket['round32'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final r16 =
        (bracket['round16'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final qMatches =
        (bracket['quarter'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final sMatches =
        (bracket['semi'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
    final fMatches =
        (bracket['final'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];

    final hasAny = r32.isNotEmpty ||
        r16.isNotEmpty ||
        qMatches.isNotEmpty ||
        sMatches.isNotEmpty ||
        fMatches.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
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
              Icon(Icons.account_tree_rounded, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Text('شجرة البطولة الإقصائية (الموسّعة)',
                  style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w800,
                      fontSize: 15)),
            ],
          ),
          const SizedBox(height: 12),
          if (!hasAny)
            Text(
                'سيظهر مخطط المواجهات الموسّع لجميع المشاركين فور تفعيل الأدوار الإقصائية.',
                style: TextStyle(color: colors.muted, fontSize: 12.5))
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r32.isNotEmpty)
                    _bracketColumn(colors, 'دور الـ 32', r32),
                  if (r16.isNotEmpty)
                    _bracketColumn(colors, 'دور الـ 16', r16),
                  if (qMatches.isNotEmpty)
                    _bracketColumn(colors, 'ربع النهائي', qMatches),
                  if (sMatches.isNotEmpty)
                    _bracketColumn(colors, 'نصف النهائي', sMatches),
                  if (fMatches.isNotEmpty)
                    _bracketColumn(colors, 'النهائي 🏆', fMatches),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _bracketColumn(AppThemeColors colors, String title,
      List<Map<String, dynamic>> matches) {
    return Container(
      width: 245,
      margin: const EdgeInsets.only(left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13)),
          const SizedBox(height: 8),
          ...matches.map((m) {
            final a = m['teamA'] as Map<String, dynamic>?;
            final b = m['teamB'] as Map<String, dynamic>?;
            final winId = m['winnerId']?.toString();
            final matchId = m['matchId']?.toString();
            final predA = (m['predictionsA'] as num?)?.toInt() ?? 0;
            final predB = (m['predictionsB'] as num?)?.toInt() ?? 0;
            final absentA = (m['absentA'] as List?)?.join('، ') ?? '';
            final absentB = (m['absentB'] as List?)?.join('، ') ?? '';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _teamSlot(
                    colors,
                    a,
                    m['scoreA'],
                    winId != null && winId == a?['id'],
                    winId != null && winId != a?['id'],
                    matchId: matchId,
                  ),
                  if (absentA.isNotEmpty)
                    Text('غاب: $absentA',
                        style: TextStyle(color: colors.muted, fontSize: 10.5)),
                  Divider(height: 12, color: colors.border),
                  _teamSlot(
                    colors,
                    b,
                    m['scoreB'],
                    winId != null && winId == b?['id'],
                    winId != null && winId != b?['id'],
                    matchId: matchId,
                  ),
                  if (absentB.isNotEmpty)
                    Text('غاب: $absentB',
                        style: TextStyle(color: colors.muted, fontSize: 10.5)),
                  if (predA + predB > 0) ...[
                    const SizedBox(height: 6),
                    Text('توقعات الجمهور 🎯: $predA vs $predB',
                        style: TextStyle(color: colors.muted, fontSize: 10.5)),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _teamSlot(AppThemeColors colors, Map<String, dynamic>? team,
      dynamic score, bool isWinner, bool isLost,
      {String? matchId}) {
    if (team == null) {
      return Align(
        alignment: Alignment.centerRight,
        child: Text('بانتظار المتأهل...',
            style: TextStyle(color: colors.muted, fontSize: 12)),
      );
    }
    final eliminated = team['eliminated'] == true || isLost;
    final cheers = (team['cheers'] as num?)?.toInt() ?? 0;
    return Row(
      children: [
        Expanded(
          child: Text(
            '${team['name']} (${team['prov']})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: eliminated
                  ? colors.danger
                  : isWinner
                      ? colors.success
                      : colors.text,
              fontWeight: isWinner ? FontWeight.w800 : FontWeight.w600,
              fontSize: 12.5,
              decoration: eliminated ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
        if (!eliminated && team['id'] != null)
          InkWell(
            onTap: _busy
                ? null
                : () => _cheerTeam(team['id'].toString(), matchId: matchId),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('🔥$cheers',
                  style: TextStyle(color: colors.warning, fontSize: 11)),
            ),
          ),
        if (score != null)
          Text('$score',
              style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 12)),
      ],
    );
  }

  Widget _buildDrawLogCard(
      AppThemeColors colors, List<Map<String, dynamic>> drawLog) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('قرعة نهائيات العراق 🇮🇶🎲',
              style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 14)),
          const SizedBox(height: 8),
          ...drawLog.map((d) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  'مباراة ${d['matchNo']}: ${d['teamA']}  ⚔️  ${d['teamB']}',
                  style: TextStyle(color: colors.text, fontSize: 12.5),
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildGroupsCard(
      AppThemeColors colors, List<Map<String, dynamic>> groups) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ترتيب المجموعات',
              style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5)),
          const SizedBox(height: 10),
          ...groups.map((g) {
            final teams =
                (g['teams'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const [];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((g['name'] ?? '').toString(),
                      style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 13)),
                  const SizedBox(height: 4),
                  ...teams.map((t) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${t['name']} (${t['prov']})',
                                style: TextStyle(
                                  color: t['eliminated'] == true
                                      ? colors.danger
                                      : colors.text,
                                  fontSize: 12.5,
                                  decoration: t['eliminated'] == true
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            Text('${t['groupPoints'] ?? 0} ن',
                                style: TextStyle(
                                    color: colors.text,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5)),
                          ],
                        ),
                      )),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAllParticipantsCard(AppThemeColors colors,
      List<Map<String, dynamic>> allTeams, bool isManager) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('جميع المشاركين والفرق (${allTeams.length})',
              style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5)),
          const SizedBox(height: 8),
          ...allTeams.map((t) {
            final elim = t['eliminated'] == true;
            final members = (t['members'] as List?)
                    ?.map((m) => (m as Map)['name'].toString())
                    .join('، ') ??
                '';
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t['name']} (${t['prov']}) ${isManager && t['code'] != null ? '· ${t['code']}' : ''}',
                          style: TextStyle(
                            color: elim ? colors.danger : colors.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            decoration: elim ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (members.isNotEmpty)
                          Text(
                            'الأعضاء: $members · جاهز: ${t['readyCount'] ?? 0}/${t['memberCount'] ?? 1}',
                            style: TextStyle(color: colors.muted, fontSize: 11.5),
                          ),
                      ],
                    ),
                  ),
                  if (!elim)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _cheerTeam(t['id'].toString()),
                      child: Text('🔥 ${t['cheers'] ?? 0}'),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMatchQuestions(
      AppThemeColors colors, List<Map<String, dynamic>> questions) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('مباراة الدور الحالي',
              style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 15)),
          const SizedBox(height: 10),
          ...questions.map((q) {
            final qid = q['id'].toString();
            final qType = (q['type'] ?? 'mcq').toString();
            final qKind = (q['kind'] ?? qType).toString();
            final opts =
                (q['opts'] as List?)?.map((e) => e.toString()).toList() ??
                    const <String>[];
            final patternLabel = qType == 'tf'
                ? 'صح وخطأ ✓✗'
                : qType == 'written'
                    ? (qKind == 'definition' ? 'كتابي · تعريف ⌨️' : 'كتابي · تعليل ⌨️')
                    : 'اختيار من متعدد';
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(patternLabel,
                            style: TextStyle(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 11)),
                      ),
                      if (q['isTrap'] == true) ...[
                        const SizedBox(width: 6),
                        Text(
                          '🪤 فخ من ${q['trapFrom'] ?? 'الخصم'}',
                          style: TextStyle(
                              color: colors.warning,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text((q['t'] ?? '').toString(),
                      style: TextStyle(
                          color: colors.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5)),
                  const SizedBox(height: 6),
                  if (qType == 'written')
                    TextField(
                      onChanged: (val) => _answers[qid] = val,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: qKind == 'definition'
                            ? 'اكتب التعريف هنا بالكيبورد...'
                            : 'اكتب التعليل هنا بالكيبورد...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    )
                  else
                    ...List.generate(opts.length, (i) {
                      final picked = _answers[qid] == i;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          onTap: () => setState(() => _answers[qid] = i),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: picked ? colors.primarySoft : colors.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color:
                                      picked ? colors.primary : colors.border),
                            ),
                            child: Text(opts[i],
                                style:
                                    TextStyle(color: colors.text, fontSize: 13)),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            );
          }),
          ElevatedButton(
            onPressed: _busy ? null : _submitMatch,
            style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 46)),
            child: const Text('تسليم نتيجة الفريق',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _buildManagerControls(
      AppThemeColors colors, String currentStage, bool isOwner, String scope) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('لوحة الإدارة والتحكم',
                  style: TextStyle(
                      color: colors.warning,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5)),
              TextButton.icon(
                onPressed: _busy ? null : _openCreateTournamentDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('بطولة جديدة'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (currentStage == 'registration') ...[
            if (isOwner)
              ElevatedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _startTournamentAsOwner('groups', 20),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('بدء البطولة الآن (حصري للمالك) 🔥'),
              )
            else
              Text('بدء البطولة حصري للمالك فقط.',
                  style: TextStyle(color: colors.muted, fontSize: 12.5)),
            const SizedBox(height: 10),
          ],
          Text('تحديد وقت الدور القادم:',
              style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(
                onPressed:
                    _busy ? null : () => _openCustomScheduleDialog('groups'),
                child: const Text('توقيت المجموعات'),
              ),
              ElevatedButton(
                onPressed:
                    _busy ? null : () => _openCustomScheduleDialog('round16'),
                child: const Text('توقيت دور الـ 16'),
              ),
              ElevatedButton(
                onPressed:
                    _busy ? null : () => _openCustomScheduleDialog('quarter'),
                child: const Text('توقيت ربع النهائي'),
              ),
              ElevatedButton(
                onPressed:
                    _busy ? null : () => _openCustomScheduleDialog('semi'),
                child: const Text('توقيت نصف النهائي'),
              ),
              ElevatedButton(
                onPressed:
                    _busy ? null : () => _openCustomScheduleDialog('final'),
                child: const Text('توقيت النهائي'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _eliminateRandomTeam,
                icon: const Icon(Icons.casino_outlined, size: 18),
                label: const Text('إقصاء عشوائي 🎲'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _useWildcard,
                icon: const Icon(Icons.style_outlined, size: 18),
                label: const Text('بطاقة الإنقاذ 🃏'),
              ),
              if (scope == 'governorate' && currentStage == 'groups')
                ElevatedButton.icon(
                  onPressed: _busy ? null : _runGovDraw,
                  icon: const Icon(Icons.shuffle_rounded, size: 18),
                  label: const Text('قرعة نهائيات العراق 🇮🇶'),
                ),
            ],
          ),
          if (currentStage == 'registration' || currentStage == 'groups') ...[
            const Divider(height: 20),
            Text('إدارة الأعضاء (إضافة / إزالة):',
                style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manageStudentCodeCtrl,
                    decoration: const InputDecoration(hintText: 'كود الطالب'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _manageTeamIdCtrl,
                    decoration: const InputDecoration(
                        hintText: 'معرف الفريق (اختياري)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ElevatedButton(
                  onPressed: _busy ? null : () => _manageMember('add'),
                  child: const Text('إضافة عضو'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _busy ? null : () => _manageMember('remove'),
                  child: const Text('إزالة عضو'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
