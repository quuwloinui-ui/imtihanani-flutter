part of 'tournament_bracket_screen.dart';

extension _TournamentMatches on _TournamentBracketScreenState {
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
                          onTap: () => _refresh(() => _answers[qid] = i),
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
