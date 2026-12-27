part of 'tournament_bracket_screen.dart';

extension _TournamentTeams on _TournamentBracketScreenState {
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
            DropdownButtonFormField<String>(
              initialValue: _teamLabel,
              hint: const Text('اسم فريقك الجديد'),
              items: [
                for (final label in _TournamentBracketScreenState._teamLabels)
                  DropdownMenuItem(value: label, child: Text(label)),
              ],
              onChanged: (label) => _refresh(() => _teamLabel = label),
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
}
