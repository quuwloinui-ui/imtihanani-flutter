part of 'tournament_bracket_screen.dart';

extension _TournamentOverview on _TournamentBracketScreenState {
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
}
