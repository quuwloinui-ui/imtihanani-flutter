import 'package:flutter/material.dart';
import '../../../core/data/local_bank_exporter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';
import '../online_quizzes_controller.dart';

class OnlineQuizzesTabs extends StatelessWidget {
  const OnlineQuizzesTabs({
    super.key,
    required this.controller,
    required this.colors,
    required this.isManager,
    required this.myCode,
    required this.myProvince,
    required this.nowMs,
    required this.friendCodeController,
    required this.onStartRandom,
    required this.onAddFriend,
    required this.onChallengeFriend,
    required this.onRespondChallenge,
    required this.onCreateQuiz,
    this.onDeleteQuiz,
    required this.onPlayQuiz,
    required this.onShowLeaderboard,
    required this.onSelfTest,
    required this.onRetryMonthly,
  });
  final OnlineQuizzesController controller;
  final AppThemeColors colors;
  final bool isManager;
  final String myCode, myProvince;
  final int nowMs;
  final TextEditingController friendCodeController;
  final VoidCallback onStartRandom, onAddFriend, onCreateQuiz, onSelfTest;
  final Future<void> Function(OnlineQuizModel quiz)? onDeleteQuiz;
  final void Function(String, String) onChallengeFriend;
  final void Function(ChallengeModel, bool) onRespondChallenge;
  final Future<void> Function(OnlineQuizModel) onPlayQuiz;
  final void Function(OnlineQuizModel) onShowLeaderboard;
  final Future<void> Function() onRetryMonthly;

  @override
  Widget build(BuildContext context) => switch (controller.tabIndex) {
        0 => _random(),
        1 => _friends(),
        2 => _quizzes(),
        _ => _monthly(),
      };

  Widget _random() =>
      ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 28), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colors.primary.withValues(alpha: 0.22),
                colors.primarySoft,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: colors.primary.withValues(alpha: 0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.12),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      colors.primary,
                      colors.primary.withValues(alpha: 0.72),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.35),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(Icons.radar_rounded,
                    size: 40, color: colors.onPrimary),
              ),
              const SizedBox(height: 14),
              Text(
                'مبارزة العشوائي — عموم العراق 🇮🇶',
                style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w900,
                    color: colors.text),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'نافس طالباً من محافظتك أو من أي محافظة عراقية على أسئلة المنهج السادس الإعدادي! تتطابق المبارزة تلقائياً عند دخول خصم.',
                style: TextStyle(fontSize: 13, color: colors.muted, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  const StatusTag('⚔️ 1 ضد 1 مباشر', tone: TagTone.primary),
                  const StatusTag('📚 منهج السادس', tone: TagTone.green),
                  if (myProvince.isNotEmpty)
                    StatusTag('📍 $myProvince', tone: TagTone.orange),
                ],
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: onStartRandom,
                icon: const Icon(Icons.bolt_rounded, size: 22),
                label: const Text('ابحث عن منافس الآن (5 دقائق)',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        InkWell(
          onTap: onSelfTest,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: colors.primarySoft,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(Icons.psychology_rounded,
                      color: colors.primary, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('تدريب الساحة الفردي',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: colors.text)),
                      const SizedBox(height: 2),
                      Text('اختبر سرعتك ودقتك في أسئلة المنهج قبل المبارزات',
                          style: TextStyle(fontSize: 12, color: colors.muted)),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 16, color: colors.primary),
              ],
            ),
          ),
        ),
      ]);

  Widget _friends() {
    final incoming = controller.challenges
        .where((c) =>
            c.toCode.toLowerCase() == myCode.toLowerCase() &&
            c.toScore == null &&
            c.winnerCode.isEmpty &&
            c.status != 'declined' &&
            c.status != 'forfeited' &&
            !c.isExpiredAt(nowMs))
        .toList();
    final friendReqs = controller.incomingFriendRequests;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                selected: controller.friendsSubTab == 0,
                label: Text('⚔️ المبارزات (${incoming.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                onSelected: (_) => controller.selectFriendsSubTab(0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                selected: controller.friendsSubTab == 1,
                label: Text('🤝 طلبات الصداقة (${friendReqs.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                onSelected: (_) => controller.selectFriendsSubTab(1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (controller.friendsSubTab == 1) ...[
          if (friendReqs.isEmpty)
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  'لا توجد طلبات صداقة واردة حالياً',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.muted),
                ),
              ),
            )
          else
            ...friendReqs.map((r) => Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colors.primarySoft,
                      child: Icon(Icons.person_add_alt_1_rounded,
                          color: colors.primary),
                    ),
                    title: Text(
                        (r['fromName'] ?? r['fromCode'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                        'معرّف: ${(r['fromCode'] ?? '').toString().toUpperCase()}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'موافقة',
                          icon: Icon(Icons.check_circle_rounded,
                              color: colors.ok),
                          onPressed: () => controller.respondFriendRequest(
                              (r['fromCode'] ?? '').toString(), true),
                        ),
                        IconButton(
                          tooltip: 'رفض',
                          icon: Icon(Icons.cancel_rounded, color: colors.error),
                          onPressed: () => controller.respondFriendRequest(
                              (r['fromCode'] ?? '').toString(), false),
                        ),
                      ],
                    ),
                  ),
                )),
          const SizedBox(height: 10),
        ],
        if (incoming.isNotEmpty) ...[
          Text('دعوات مبارزة واردة ⚔️',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: colors.primary)),
          const SizedBox(height: 8),
          ...incoming.map((c) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      colors.primarySoft,
                      colors.surface,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: colors.primary.withValues(alpha: 0.45),
                      width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: colors.primary,
                          child: Icon(Icons.sports_kabaddi_rounded,
                              color: colors.onPrimary, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${c.fromName} يتحداك!',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14.5)),
                              Text(c.quizTitle,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                        if (c.expiresAt != null)
                          StatusTag(
                            '⏱ ${((c.expiresAt! - nowMs) / 60000).ceil().clamp(1, 5)}د',
                            tone: TagTone.orange,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                          child: ElevatedButton.icon(
                              onPressed: () => onRespondChallenge(c, true),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('قبول المبارزة'))),
                      const SizedBox(width: 8),
                      OutlinedButton(
                          onPressed: () => onRespondChallenge(c, false),
                          child: const Text('رفض')),
                    ]),
                  ],
                ),
              )),
          const SizedBox(height: 12),
        ],
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إضافة زميل للمبارزات',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                const SizedBox(height: 4),
                Text(
                    'أضف كود صديقك مرة واحدة، وتحداه مباشرة في أي وقت.',
                    style: TextStyle(fontSize: 12, color: colors.muted)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: TextField(
                              controller: friendCodeController,
                              decoration: const InputDecoration(
                                  hintText: 'كود الصديق (مثلاً g_12345)',
                                  isDense: true)))),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                      onPressed: onAddFriend,
                      icon: const Icon(Icons.person_add_rounded, size: 18),
                      label: const Text('إضافة')),
                ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('أصدقاء الساحة (${controller.friends.length})',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: colors.text)),
        const SizedBox(height: 8),
        if (controller.friends.isEmpty)
          Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                      child: Text('لا يوجد أصدقاء مضافون بعد',
                          style: TextStyle(color: colors.muted)))))
        else
          ...controller.friends.map((f) {
            final code = (f['code'] ?? '').toString();
            final name = (f['name'] ?? code).toString();
            final prov = (f['prov'] ?? '').toString();
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: ListTile(
                leading: CircleAvatar(
                    backgroundColor: colors.primary,
                    child: Text(name.isNotEmpty ? name[0] : '؟',
                        style: TextStyle(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.w800))),
                title: Text(name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(prov.isNotEmpty ? '$code · $prov' : code,
                    style: TextStyle(fontSize: 12, color: colors.muted)),
                trailing: ElevatedButton.icon(
                    onPressed: () => onChallengeFriend(code, name),
                    icon: const Icon(Icons.sports_kabaddi_rounded, size: 16),
                    label: const Text('مبارزة')),
              ),
            );
          }),
      ],
    );
  }

  Widget _quizzes() =>
      ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 28), children: [
        _CustomOnlineQuizBuilderCard(
          colors: colors,
          onStartQuiz: onPlayQuiz,
        ),
        const SizedBox(height: 12),
        if (isManager) ...[
          ElevatedButton.icon(
              onPressed: onCreateQuiz,
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('إنشاء بطولة أونلاين جديدة')),
          const SizedBox(height: 12)
        ],
        if (controller.quizzes.isEmpty)
          Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                      child: Text('لا توجد بطولات حالياً',
                          style: TextStyle(color: colors.muted)))))
        else
          ...controller.quizzes.map((quiz) {
            final status = quiz.statusAt(nowMs);
            final open = status == 'open';
            return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: open
                          ? colors.ok.withValues(alpha: 0.45)
                          : colors.border,
                      width: open ? 1.5 : 1),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: open
                                ? colors.okBg
                                : colors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.emoji_events_rounded,
                              color: open ? colors.ok : colors.primary,
                              size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(quiz.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15.5))),
                        StatusTag(
                            open
                                ? 'مباشرة الآن'
                                : (status == 'up' ? 'قريباً' : 'منتهية'),
                            tone: open
                                ? TagTone.green
                                : (status == 'up'
                                    ? TagTone.orange
                                    : TagTone.neutral))
                      ]),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          StatusTag('⏱ ${quiz.mins} دقيقة',
                              tone: TagTone.neutral),
                          const StatusTag('🌐 مفتوحة 24 ساعة', tone: TagTone.green),
                          StatusTag(
                              '📅 ${Formatters.formatDateTime(quiz.start)}',
                              tone: TagTone.neutral),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        if (open && quiz.myScore == null)
                          Expanded(
                              child: ElevatedButton.icon(
                                  onPressed: () => onPlayQuiz(quiz),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('دخول البطولة')))
                        else if (quiz.myScore != null)
                          Expanded(
                              child: StatusTag('درجتك: ${quiz.myScore}',
                                  tone: TagTone.green)),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                            onPressed: () => onShowLeaderboard(quiz),
                            icon:
                                const Icon(Icons.leaderboard_rounded, size: 18),
                            label: const Text('المتصدرون')),
                        if (isManager && onDeleteQuiz != null) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'حذف البطولة',
                            onPressed: () => onDeleteQuiz!(quiz),
                            icon: Icon(Icons.delete_outline_rounded, color: colors.error),
                          ),
                        ]
                      ]),
                    ]));
          }),
      ]);

  Widget _monthly() {
    if (controller.loadingMonthlyLeaderboard) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.monthlyLeaderboardError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(controller.monthlyLeaderboardError!,
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: onRetryMonthly,
                child: const Text('تحميل الترتيب الشهري')),
          ],
        ),
      );
    }
    final leaderboard = controller.monthlyLeaderboard;
    if (leaderboard == null) {
      return Center(
          child: ElevatedButton(
              onPressed: onRetryMonthly,
              child: const Text('تحميل الترتيب الشهري')));
    }
    final top50 =
        ((leaderboard['top50'] as List?) ?? []).whereType<Map>().toList();
    final rank = leaderboard['myRank'];
    final score = leaderboard['myScore'] ?? 0;
    final total = leaderboard['totalPlayers'] ?? 0;
    final top3 = top50.take(3).toList();

    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    colors.primary,
                    colors.primary.withValues(alpha: 0.75)
                  ], begin: Alignment.topRight, end: Alignment.bottomLeft),
                  borderRadius: BorderRadius.circular(22)),
              child: Column(children: [
                Text(
                    rank != null
                        ? (rank <= 50
                            ? '🏆 أنت ضمن أفضل 50! ترتيبك: #$rank'
                            : 'ترتيبك الشهري: $rank من أصل $total متسابق')
                        : 'لم تشارك في بطولات هذا الشهر بعد',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: colors.onPrimary),
                    textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text('مجموع نقاطك هذا الشهر: $score نقطة',
                    style: TextStyle(
                        fontSize: 13.5,
                        color: colors.onPrimary.withValues(alpha: 0.9)))
              ])),
          if (top3.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('منصة الأبطال 🥇🥈🥉',
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: colors.text)),
            const SizedBox(height: 8),
            Row(
              children: top3.map((row) {
                final item = Map<String, dynamic>.from(row);
                final r = (item['rank'] as num?)?.toInt() ?? 1;
                final medal = r == 1 ? '🥇' : (r == 2 ? '🥈' : '🥉');
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: r == 1 ? colors.primarySoft : colors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: r == 1
                            ? colors.primary.withValues(alpha: 0.5)
                            : colors.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(medal, style: const TextStyle(fontSize: 26)),
                        const SizedBox(height: 4),
                        Text('${item['name'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 12.5)),
                        const SizedBox(height: 2),
                        Text('${item['score']} ن',
                            style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                color: colors.primary)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 14),
          Text('قائمة أفضل 50 متسابقاً هذا الشهر',
              style:
                  TextStyle(fontWeight: FontWeight.w800, color: colors.text)),
          const SizedBox(height: 8),
          if (top50.isEmpty)
            Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                        child: Text('لا توجد نتائج مسجلة هذا الشهر بعد',
                            style: TextStyle(color: colors.muted)))))
          else
            ...top50.map((row) {
              final item = Map<String, dynamic>.from(row);
              final itemRank = (item['rank'] as num?)?.toInt() ?? 0;
              final me = item['me'] == true;
              final prov = '${item['prov'] ?? ''}';
              return Card(
                  color: me ? colors.primarySoft : null,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                      leading: CircleAvatar(
                          backgroundColor:
                              itemRank <= 3 ? colors.warn : colors.primarySoft,
                          child: Text(
                              itemRank == 1
                                  ? '🥇'
                                  : (itemRank == 2
                                      ? '🥈'
                                      : (itemRank == 3 ? '🥉' : '$itemRank')),
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: colors.text))),
                      title: Text('${item['name'] ?? ''}',
                          style: TextStyle(
                              fontWeight:
                                  me ? FontWeight.w800 : FontWeight.w600)),
                      subtitle: prov.isNotEmpty
                          ? Text(prov,
                              style:
                                  TextStyle(fontSize: 12, color: colors.muted))
                          : null,
                      trailing: Text('${item['score']} نقطة',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: colors.primary))));
            }),
        ]);
  }
}


class _CustomOnlineQuizBuilderCard extends StatefulWidget {
  const _CustomOnlineQuizBuilderCard({
    required this.colors,
    required this.onStartQuiz,
  });

  final AppThemeColors colors;
  final Future<void> Function(OnlineQuizModel) onStartQuiz;

  @override
  State<_CustomOnlineQuizBuilderCard> createState() =>
      _CustomOnlineQuizBuilderCardState();
}

class _CustomOnlineQuizBuilderCardState
    extends State<_CustomOnlineQuizBuilderCard> {
  String _subject = LocalBankExporter.allSevenSubjects.first;
  bool _fullChapter = true;
  final Set<String> _selectedTopics = {};
  String _mode = 'mixed';
  int _mins = 15;
  int _questionCount = 15;

  static const _durations = [5, 10, 15, 30];
  static const _counts = [10, 15, 30];

  static const _modes = <(String, String)>[
    ('mixed', 'الأنماط الأربعة (مختلط)'),
    ('mcq', 'اختيار من متعدد'),
    ('tf', 'صح / خطأ'),
    ('fill', 'ملء الفراغ / ناتج مباشر'),
    ('written', 'مقالي / كتابي'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final allTopics = LocalBankExporter.chaptersForSubject(_subject);
    _selectedTopics.removeWhere((t) => !allTopics.contains(t));

    final availableCount = _fullChapter
        ? LocalBankExporter.filterBankQuestions(subject: _subject).length
        : _selectedTopics.fold<int>(
            0,
            (sum, t) =>
                sum +
                LocalBankExporter.filterBankQuestions(
                  subject: _subject,
                  chapter: t,
                ).length,
          );
    final effectiveCount =
        availableCount < _questionCount ? availableCount : _questionCount;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c.primarySoft, c.surface],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.primary.withValues(alpha: 0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'اختبار أونلاين مخصّص',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: c.text,
                  ),
                ),
              ),
              StatusTag('متاح $availableCount سؤال', tone: TagTone.primary),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'اختر المادة والموضوع أو عدة مواضيع أو الفصل كاملاً، وحدّد الوقت (5–30 دقيقة) وعدد الأسئلة (10، 15، 30). في المسائل الرياضية يكفي الناتج فقط وسيظهر الحل كاملاً.',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _subject,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'المادة'),
            items: LocalBankExporter.allSevenSubjects
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _subject = v;
                  _fullChapter = true;
                  _selectedTopics.clear();
                });
              }
            },
          ),
          const SizedBox(height: 10),
          Text(
            'الموضوع / المواضيع / الفصل كاملاً:',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 12.5, color: c.text),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
              ChoiceChip(
                label: const Text('الفصل كاملاً (كل المواضيع)',
                    style: TextStyle(fontSize: 12)),
                selected: _fullChapter,
                onSelected: (_) {
                  setState(() {
                    _fullChapter = true;
                    _selectedTopics.clear();
                  });
                },
              ),
              ...allTopics.map((topic) {
                final sel = !_fullChapter && _selectedTopics.contains(topic);
                return FilterChip(
                  label: Text(topic, style: const TextStyle(fontSize: 11.5)),
                  selected: sel,
                  onSelected: (checked) {
                    setState(() {
                      _fullChapter = false;
                      if (checked) {
                        _selectedTopics.add(topic);
                      } else {
                        _selectedTopics.remove(topic);
                        if (_selectedTopics.isEmpty) {
                          _fullChapter = true;
                        }
                      }
                    });
                  },
                );
              }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _mode,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'نمط الأسئلة (الأنماط الأربعة)'),
            items: _modes
                .map((m) => DropdownMenuItem(value: m.$1, child: Text(m.$2)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _mode = v);
            },
          ),
          const SizedBox(height: 10),
          Text(
            'عدد الأسئلة:',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 12.5, color: c.text),
          ),
          const SizedBox(height: 6),
          Row(
            children: _counts
                .map((cnt) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Center(
                            child: Text('$cnt سؤال',
                                style: const TextStyle(fontSize: 12)),
                          ),
                          selected: _questionCount == cnt,
                          onSelected: (_) =>
                              setState(() => _questionCount = cnt),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 10),
          Text(
            'الوقت:',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 12.5, color: c.text),
          ),
          const SizedBox(height: 6),
          Row(
            children: _durations
                .map((d) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Center(
                            child: Text('$d د',
                                style: const TextStyle(fontSize: 12)),
                          ),
                          selected: _mins == d,
                          onSelected: (_) => setState(() => _mins = d),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: availableCount == 0
                ? null
                : () {
                    final quiz = LocalBankExporter.buildCustomOnlineQuiz(
                      subject: _subject,
                      chapters: _selectedTopics.toList(),
                      fullChapter: _fullChapter,
                      durationMins: _mins,
                      questionCount: _questionCount,
                      mode: _mode,
                    );
                    widget.onStartQuiz(quiz);
                  },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('ابدأ الاختبار ($effectiveCount سؤال · $_mins دقيقة)'),
          ),
        ],
      ),
    );
  }
}
