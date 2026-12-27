part of 'study_room_screen.dart';

extension _StudySolo on StudyRoomState {
  List<Widget> _buildSoloStudyWidgets(AppThemeColors c) {
    final method = StudyRoomState._studyMethods[_clock.method];
    final isCustom = method['id'] == 'custom';
    final totalPhaseSec = _clock.duration;
    final progress = (1 - (_soloRemainingSec / totalPhaseSec)).clamp(0.0, 1.0);
    final phaseColor = _clock.resting ? c.ok : c.primary;
    final steps = (method['steps'] as List).cast<String>();

    return [
      // ─── بطاقة المؤقت الرئيسية ───
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusTag(
                  _clock.resting ? 'وقت الاستراحة' : 'وقت التركيز',
                  tone: _clock.resting ? TagTone.green : TagTone.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    method['title'].toString(),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: c.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 170,
                height: 170,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 170,
                      height: 170,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        backgroundColor: c.border,
                        valueColor: AlwaysStoppedAnimation<Color>(phaseColor),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatMmSs(_soloRemainingSec),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            color: c.text,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _clock.resting
                              ? 'استراحة ${_currentBreakMinutes()} دقيقة'
                              : 'دراسة ${_currentStudyMinutes()} دقيقة',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _toggleRunning,
                    icon: Icon(_clock.running
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded),
                    label: Text(_clock.running ? 'إيقاف مؤقت' : 'ابدأ الآن'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: phaseColor,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _resetSoloTimer,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Icon(Icons.refresh_rounded, size: 20),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _toggleSoloPhase,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _clock.resting ? 'للدراسة' : 'للاستراحة',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: c.border),
            const SizedBox(height: 10),
            Row(
              children: [
                _StatPill(
                  label: 'جلسات منجزة',
                  value: '${_clock.sessions}',
                  colors: c,
                ),
                Container(width: 1, height: 26, color: c.border),
                _StatPill(
                  label: 'دقائق فردية',
                  value: '${_clock.minutes} د',
                  colors: c,
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),

      // ─── اختيار المادة وفتح ملاحظاتها ───
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'المادة الحالية',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _clock.subject,
                      isDense: true,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: kSevenSubjects
                          .map((s) => DropdownMenuItem(
                                value: s,
                                child: Text(s,
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          _refresh(() => _clock.subject = v);
                          unawaited(_clock.save());
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => Directionality(
                            textDirection: TextDirection.rtl,
                            child: Scaffold(
                              appBar: AppBar(
                                title: Text('ملاحظات ${_clock.subject}'),
                              ),
                              body: SubjectNotesScreen(
                                  initialSubject: _clock.subject),
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
                    label: const Text('ملاحظاتها'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),

      // ─── اختيار طريقة الدراسة بشكل مبسط ───
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'طريقة الدراسة',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: c.text,
                      ),
                    ),
                  ),
                  Text(
                    '${_currentStudyMinutes()}د / ${_currentBreakMinutes()}د',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      List.generate(StudyRoomState._studyMethods.length, (i) {
                    final m = StudyRoomState._studyMethods[i];
                    final active = i == _clock.method;
                    return Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: InkWell(
                        onTap: () => _selectStudyMethod(i),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: active ? c.primarySoft : c.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: active ? c.primary : c.border,
                            ),
                          ),
                          child: Text(
                            m['title'].toString(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: active ? c.primary : c.text,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                method['desc'].toString(),
                style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.45),
              ),
              if (isCustom) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text('الدراسة: ${_clock.customStudy} د',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: c.text)),
                          Expanded(
                            child: Slider(
                              min: 10,
                              max: 120,
                              divisions: 22,
                              value: _clock.customStudy.toDouble(),
                              onChangeEnd: (_) => unawaited(_clock.save()),
                              onChanged: (v) {
                                _refresh(() {
                                  _clock.customStudy = v.round();
                                  if (!_clock.underway && !_clock.resting) {
                                    _clock.reset(_clock.customStudy * 60);
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Text('الاستراحة: ${_clock.customBreak} د',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: c.text)),
                          Expanded(
                            child: Slider(
                              min: 3,
                              max: 30,
                              divisions: 27,
                              value: _clock.customBreak.toDouble(),
                              onChangeEnd: (_) => unawaited(_clock.save()),
                              onChanged: (v) {
                                _refresh(() {
                                  _clock.customBreak = v.round();
                                  if (!_clock.underway && _clock.resting) {
                                    _clock.reset(_clock.customBreak * 60);
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              InkWell(
                onTap: () =>
                    _refresh(() => _showMethodSteps = !_showMethodSteps),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        _showMethodSteps
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: c.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _showMethodSteps
                            ? 'إخفاء خطوات التطبيق'
                            : 'عرض خطوات التطبيق',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showMethodSteps) ...[
                const SizedBox(height: 6),
                ...steps.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              size: 15, color: c.ok),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s,
                              style: TextStyle(
                                  fontSize: 12.5, height: 1.4, color: c.text),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ],
          ),
        ),
      ),
    ];
  }
}
