part of 'tournament_bracket_screen.dart';

extension _TournamentTree on _TournamentBracketScreenState {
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
}
