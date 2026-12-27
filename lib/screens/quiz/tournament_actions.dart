part of 'tournament_bracket_screen.dart';

extension _TournamentActions on _TournamentBracketScreenState {
  Future<void> _startTournamentAsOwner(String stage, int durationMins) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.startTournament({
        'tournamentId': trn['id'],
        'stage': stage,
        'durationMins': durationMins,
        'notify': true,
      });
      if (!mounted) return;
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم بدء البطولة وإرسال إشعار للجميع! 🔥');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _scheduleStage(String stage, int delayMins, int durationMins) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    _refresh(() => _busy = true);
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
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تحديد موعد وتفعيل الدور بنجاح! 📅');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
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
    _refresh(() => _busy = true);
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
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(
          context, action == 'add' ? 'تمت إضافة العضو بنجاح ✅' : 'تمت إزالة العضو');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _eliminateRandomTeam() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.eliminateTournamentTeam({
        'tournamentId': trn['id'],
        'random': true,
        'reason': 'إقصاء عشوائي',
      });
      if (!mounted) return;
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم إقصاء فريق عشوائياً وشطبه من الشجرة 🎲');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _useWildcard() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .wildcardTournament(trn['id'].toString());
      if (!mounted) return;
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context,
          'بطاقة الإنقاذ: عودة فريق ${res['revivedTeamName'] ?? ''} للبطولة! 🃏');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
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
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.substituteTournamentMember(
        trn['id'].toString(),
        subCode,
        replaceCode: repCode.isNotEmpty ? repCode : null,
      );
      if (!mounted) return;
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تحديث قائمة الاحتياط والتبديل بنجاح 🔄');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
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
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .tournamentTrapCandidates(trn['id'].toString());
      if (!mounted) return;
      _refresh(() => _busy = false);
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
      _refresh(() => _busy = true);
      final setRes = await QuizRepository.instance
          .setTournamentTrap(trn['id'].toString(), pickedId);
      if (!mounted) return;
      _refresh(() {
        _tournament =
            setRes['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم زرع الفخ المنهجي لخصمك بنجاح! 🪤');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _cheerTeam(String teamId, {String? matchId}) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.cheerTournamentTeam(
        trn['id'].toString(),
        teamId,
        matchId: matchId,
      );
      if (!mounted) return;
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم إرسال تشجيعك للفريق! 🔥');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _runGovDraw() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .govDrawTournament(trn['id'].toString());
      if (!mounted) return;
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تمت قرعة نهائيات العراق بنجاح! 🇮🇶🎲');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }
}
