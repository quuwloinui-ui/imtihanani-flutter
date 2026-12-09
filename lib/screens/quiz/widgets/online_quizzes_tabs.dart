import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';
import '../online_quizzes_controller.dart';

class OnlineQuizzesTabs extends StatelessWidget {
  const OnlineQuizzesTabs(
      {super.key,
      required this.controller,
      required this.colors,
      required this.isManager,
      required this.myCode,
      required this.myProvince,
      required this.nowMs,
      required this.friendCodeController,
      required this.onStartRandom,
      required this.onAddFriend,
      required this.onRespondFriend,
      required this.onChallengeFriend,
      required this.onRespondChallenge,
      required this.onEnterChallengeRoom,
      required this.onCreateQuiz,
      required this.onPlayQuiz,
      required this.onShowLeaderboard,
      required this.onSelfTest,
      required this.onRetryMonthly});
  final OnlineQuizzesController controller;
  final AppThemeColors colors;
  final bool isManager;
  final String myCode, myProvince;
  final int nowMs;
  final TextEditingController friendCodeController;
  final VoidCallback onStartRandom, onAddFriend, onCreateQuiz, onSelfTest;
  final void Function(String, bool) onRespondFriend;
  final void Function(String, String) onChallengeFriend;
  final void Function(ChallengeModel, bool) onRespondChallenge;
  final void Function(ChallengeModel) onEnterChallengeRoom;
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
      ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 28), children: [
        Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  colors.primary.withValues(alpha: 0.18),
                  colors.primarySoft
                ], begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.circular(22),
                border:
                    Border.all(color: colors.primary.withValues(alpha: 0.35))),
            child: Column(children: [
              Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                      color: colors.primary, shape: BoxShape.circle),
                  child: Icon(Icons.radar_rounded,
                      size: 36, color: colors.onPrimary)),
              const SizedBox(height: 12),
              Text('تحدي الأونلاين المفتوح 24 ساعة 🇮🇶',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.text),
                  textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(
                  'مفتوح على مدار 24 ساعة! يختار لك أسئلة متنوعة من بنك الأسئلة دون تكرار قدر المستطاع لتنافس متسابقاً من محافظات العراق.',
                  style:
                      TextStyle(fontSize: 13, color: colors.muted, height: 1.5),
                  textAlign: TextAlign.center),
              const SizedBox(height: 10),
              if (myProvince.isNotEmpty)
                StatusTag('محافظتك: $myProvince', tone: TagTone.primary),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                  onPressed: onStartRandom,
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('ابحث عن متسابق الآن (24 ساعة)'),
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50))),
            ])),
        const SizedBox(height: 14),
        Card(
            child: ListTile(
                leading: Icon(Icons.science_rounded, color: colors.primary),
                title: const Text('اختبر نفسك بالمادة',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('تدريب ذاتي سريع على أسئلة السادس إعدادي'),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                onTap: onSelfTest)),
      ]);

  Widget _friends() {
    final incoming = controller.challenges
        .where((c) =>
            c.toCode.toLowerCase() == myCode.toLowerCase() &&
            c.toScore == null &&
            c.winnerCode.isEmpty &&
            c.status != 'declined' &&
            c.status != 'cancelled')
        .toList();
    final outgoingWaiting = controller.challenges
        .where((c) =>
            c.fromCode.toLowerCase() == myCode.toLowerCase() &&
            c.toCode != 'RANDOM' &&
            c.fromScore == null &&
            c.winnerCode.isEmpty &&
            c.status != 'declined' &&
            c.status != 'cancelled' &&
            !c.bothReady)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (controller.friendRequests.isNotEmpty) ...[
          Text('طلبات الصداقة الواردة 👋',
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: colors.primary)),
          const SizedBox(height: 8),
          ...controller.friendRequests.map((req) {
            final fromCode = (req['fromCode'] ?? '').toString();
            final fromName = (req['fromName'] ?? fromCode).toString();
            final fromProv = (req['fromProv'] ?? '').toString();
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '$fromName ($fromCode) أرسل لك طلب صداقة',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (fromProv.isNotEmpty)
                      Text('المحافظة: $fromProv',
                          style: TextStyle(fontSize: 12, color: colors.muted)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => onRespondFriend(fromCode, true),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('موافقة'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => onRespondFriend(fromCode, false),
                        child: const Text('رفض'),
                      ),
                    ]),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
        ],
        if (incoming.isNotEmpty) ...[
          Text('دعوات التحدي الواردة 🔔',
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: colors.primary)),
          const SizedBox(height: 8),
          ...incoming.map((c) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${c.fromName} يتحداك في: ${c.quizTitle}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        'لن يبدأ التحدي إلا بعد دخولكما معاً لغرفة التحدي',
                        style: TextStyle(fontSize: 11.5, color: colors.muted),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                            child: ElevatedButton.icon(
                                onPressed: () => onRespondChallenge(c, true),
                                icon: const Icon(Icons.meeting_room_rounded),
                                label: const Text('موافقة ودخول الغرفة'))),
                        const SizedBox(width: 8),
                        OutlinedButton(
                            onPressed: () => onRespondChallenge(c, false),
                            child: const Text('رفض')),
                      ]),
                    ],
                  ),
                ),
              )),
          const SizedBox(height: 12),
        ],
        if (outgoingWaiting.isNotEmpty) ...[
          Text('تحديات بانتظار دخول الغرفة ⏳',
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: colors.text)),
          const SizedBox(height: 8),
          ...outgoingWaiting.map((c) => Card(
                child: ListTile(
                  title: Text('تحدي ضد ${c.toName}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(c.quizTitle,
                      style: TextStyle(fontSize: 12, color: colors.muted)),
                  trailing: ElevatedButton(
                    onPressed: () => onEnterChallengeRoom(c),
                    child: const Text('دخول الغرفة'),
                  ),
                ),
              )),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إرسال طلب صداقة',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                    'أدخل كود صديقك لإرسال طلب صداقة؛ سيُضاف إلى قائمتك فور موافقته.',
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
                  ElevatedButton(
                      onPressed: onAddFriend, child: const Text('إرسال طلب')),
                ]),
                if (controller.sentFriendRequests.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: controller.sentFriendRequests
                        .map((s) => StatusTag(
                              'بانتظار موافقة ${s['toName'] ?? s['toCode']}',
                              tone: TagTone.orange,
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('قائمة أصدقائي (${controller.friends.length})',
            style: TextStyle(fontWeight: FontWeight.w800, color: colors.text)),
        const SizedBox(height: 8),
        if (controller.friends.isEmpty)
          Card(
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
              child: ListTile(
                leading: CircleAvatar(
                    backgroundColor: colors.primarySoft,
                    child: Text(name.isNotEmpty ? name[0] : '؟',
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w800))),
                title: Text(name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(prov.isNotEmpty ? '$code · $prov' : code,
                    style: TextStyle(fontSize: 12, color: colors.muted)),
                trailing: ElevatedButton.icon(
                    onPressed: () => onChallengeFriend(code, name),
                    icon: const Icon(Icons.sports_kabaddi_rounded, size: 16),
                    label: const Text('تحدي')),
              ),
            );
          }),
      ],
    );
  }

  Widget _quizzes() =>
      ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 28), children: [
        if (isManager) ...[
          ElevatedButton.icon(
              onPressed: onCreateQuiz,
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('إنشاء مسابقة أونلاين جديدة')),
          const SizedBox(height: 12)
        ],
        if (controller.quizzes.isEmpty)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                      child: Text('لا توجد مسابقات مجدولة حالياً',
                          style: TextStyle(color: colors.muted)))))
        else
          ...controller.quizzes.map((quiz) {
            final status = quiz.statusAt(nowMs);
            final open = status == 'open';
            return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(quiz.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5))),
                            StatusTag(
                                quiz.open24h
                                    ? 'مفتوحة 24 ساعة'
                                    : (open
                                        ? 'مفتوحة'
                                        : (status == 'up' ? 'قريباً' : 'منتهية')),
                                tone: open
                                    ? TagTone.green
                                    : (status == 'up'
                                        ? TagTone.orange
                                        : TagTone.neutral))
                          ]),
                          const SizedBox(height: 6),
                          Text(
                              'المدة: ${quiz.mins} دقيقة · البداية: ${Formatters.formatDateTime(quiz.start)}',
                              style:
                                  TextStyle(fontSize: 12, color: colors.muted)),
                          const SizedBox(height: 10),
                          Row(children: [
                            if (open && quiz.myScore == null)
                              Expanded(
                                  child: ElevatedButton(
                                      onPressed: () => onPlayQuiz(quiz),
                                      child: const Text('دخول المسابقة')))
                            else if (quiz.myScore != null)
                              Expanded(
                                  child: StatusTag('درجتك: ${quiz.myScore}',
                                      tone: TagTone.green)),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                                onPressed: () => onShowLeaderboard(quiz),
                                icon: const Icon(Icons.leaderboard_rounded,
                                    size: 18),
                                label: const Text('المتصدرون'))
                          ]),
                        ])));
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
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    colors.primary,
                    colors.primary.withValues(alpha: 0.75)
                  ], begin: Alignment.topRight, end: Alignment.bottomLeft),
                  borderRadius: BorderRadius.circular(20)),
              child: Column(children: [
                Text(
                    rank != null
                        ? (rank <= 50
                            ? '🏆 أنت ضمن أفضل 50! ترتيبك: #$rank'
                            : 'ترتيبك الشهري: $rank من أصل $total متسابق')
                        : 'لم تشارك في مسابقات هذا الشهر بعد',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: colors.onPrimary),
                    textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text('مجموع نقاطك هذا الشهر: $score نقطة',
                    style: TextStyle(
                        fontSize: 13.5,
                        color: colors.onPrimary.withValues(alpha: 0.9)))
              ])),
          const SizedBox(height: 14),
          Text('قائمة أفضل 50 متسابقاً هذا الشهر',
              style:
                  TextStyle(fontWeight: FontWeight.w800, color: colors.text)),
          const SizedBox(height: 8),
          if (top50.isEmpty)
            Card(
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
