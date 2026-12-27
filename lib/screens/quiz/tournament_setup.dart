part of 'tournament_bracket_screen.dart';

extension _TournamentSetup on _TournamentBracketScreenState {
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
                    initialValue: pickedSubject,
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
                    initialValue: pickedMode,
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
                    initialValue: pickedScope,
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
                    initialValue: pickedQCount,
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
    _refresh(() => _busy = true);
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
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>?;
        _busy = false;
      });
      showAppToast(context, 'تم إنشاء البطولة بنجاح! 🔥');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _submitMatch() async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.submitTournamentMatch(
        trn['id'].toString(),
        _answers,
      );
      if (!mounted) return;
      _refresh(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تسليم نتيجة فريقك: ${res['score']} نقطة ✅');
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }
}
