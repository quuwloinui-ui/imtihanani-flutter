import '../tribes/tribe_screen.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/data/local_bank_exporter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';
import '../online_quizzes_controller.dart';
import '../battle_royale_screen.dart';
import '../tournament_bracket_screen.dart';
import '../boss_raid_screen.dart';
import '../millionaire_screen.dart';
import 'season_panel.dart';
import '../../../repositories/quiz_repository.dart';
import '../blitz_100s_screen.dart';
import '../conquest_map_screen.dart';
import 'challenge_setup_sheet.dart';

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
    0 => _random(context),
    1 => _friends(context),
    2 => _quizzes(context),
    _ => SeasonPanel(onRanking: controller.updateRanking, student: !isManager),
  };

  Widget _random(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          onPressed: () => controller.selectTab(3),
          icon: const Icon(Icons.leaderboard_outlined),
          label: const Text('أفضل 20'),
        ),
      ),
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: colors.panel(featured: true),
        child: Row(
          children: [
            colors.tileIcon(
              Icons.local_fire_department_outlined,
              colors.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'الباتل رويال الوزاري · حتى 500 طالب',
                          style: TextStyle(
                            color: colors.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        isManager
                            ? Icons.verified_user_rounded
                            : Icons.lock_outline_rounded,
                        size: 14,
                        color: isManager ? colors.primary : colors.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'تصفيات بإدارة القائد + اختيار الفصل وحرب المحافظات',
                    style: TextStyle(color: colors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BattleRoyaleScreen()),
              ),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'ادخل',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.border, width: .5),
        ),
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primarySoft,
              ),
              child: Icon(Icons.radar_rounded, size: 30, color: colors.primary),
            ),
            const SizedBox(height: 14),
            Text(
              'مبارزة عشوائية 1 ضد 1',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: colors.text,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'نافس طالباً من محافظات العراق على أسئلة المنهج. اختر المادة وعدد الأسئلة وسيتم ربطك تلقائياً.',
              style: TextStyle(fontSize: 13, color: colors.muted, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onStartRandom,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text(
                'ابحث عن منافس',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      InkWell(
        onTap: onSelfTest,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.border, width: .5),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.psychology_outlined,
                  color: colors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تدريب فردي',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'اختبر نفسك في أسئلة المنهج قبل المبارزات',
                      style: TextStyle(fontSize: 12, color: colors.muted),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: colors.muted,
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _friends(BuildContext context) {
    final meLow = myCode.toLowerCase();
    final incoming = controller.challenges
        .where(
          (c) =>
              c.toCode.toLowerCase() == meLow &&
              c.toScore == null &&
              c.winnerCode.isEmpty &&
              c.status != 'declined' &&
              c.status != 'forfeited' &&
              c.status != 'cancelled' &&
              !c.isExpiredAt(nowMs),
        )
        .toList();
    final recentDuels = controller.challenges
        .where(
          (c) =>
              c.toCode != 'RANDOM' &&
              (c.fromCode.toLowerCase() == meLow ||
                  c.toCode.toLowerCase() == meLow) &&
              !incoming.any((inc) => inc.id == c.id) &&
              (c.winnerCode.isNotEmpty ||
                  c.status == 'completed' ||
                  c.status == 'accepted' ||
                  (c.status == 'pending' && !c.isExpiredAt(nowMs))),
        )
        .take(5)
        .toList();
    final friendReqs = controller.incomingFriendRequests;
    Future<void> action(String path, String code) async {
      try {
        if (path == 'friends/remove' &&
            await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('إلغاء الصداقة؟'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('تراجع'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('إلغاء الصداقة'),
                      ),
                    ],
                  ),
                ) !=
                true) {
          return;
        }
        await QuizRepository.instance.api.post(path, {'code': code});
        if (!context.mounted) return;
        if (path == 'study/friend') {
          controller.selectTab(3);
          return;
        }
        await controller.load();
      } catch (e) {
        if (context.mounted) showAppToast(context, e.toString(), isError: true);
      }
    }

    final outgoingReqs = controller.outgoingFriendRequests;
    Future<void> handleFriendResp(String fromCode, bool accept) async {
      try {
        await controller.respondFriendRequest(fromCode, accept);
        if (context.mounted) {
          showAppToast(
            context,
            accept
                ? 'تم قبول الصداقة! يمكنكما التحدي الآن 🤝'
                : 'تم رفض طلب الصداقة',
          );
        }
      } catch (e) {
        if (context.mounted) showAppToast(context, e.toString(), isError: true);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border, width: .5),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SubSegment(
                  label: 'المبارزات (${incoming.length})',
                  selected: controller.friendsSubTab == 0,
                  colors: colors,
                  onTap: () => controller.selectFriendsSubTab(0),
                ),
              ),
              Expanded(
                child: _SubSegment(
                  label: 'طلبات الصداقة (${friendReqs.length})',
                  selected: controller.friendsSubTab == 1,
                  colors: colors,
                  onTap: () => controller.selectFriendsSubTab(1),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (controller.friendsSubTab == 0 && friendReqs.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.primary.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.person_add_alt_1_rounded,
                      color: colors.primary,
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'لديك ${friendReqs.length} طلب صداقة وارد',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: colors.text,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => controller.selectFriendsSubTab(1),
                      child: const Text('عرض الكل'),
                    ),
                  ],
                ),
                ...friendReqs
                    .take(2)
                    .map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${(r['fromName'] ?? r['fromCode'] ?? '').toString()} (${(r['fromCode'] ?? '').toString().toUpperCase()})',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: colors.text,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              tooltip: 'موافقة',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.check_circle_rounded,
                                color: colors.ok,
                              ),
                              onPressed: () => handleFriendResp(
                                (r['fromCode'] ?? '').toString(),
                                true,
                              ),
                            ),
                            IconButton(
                              tooltip: 'رفض',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.cancel_rounded,
                                color: colors.error,
                              ),
                              onPressed: () => handleFriendResp(
                                (r['fromCode'] ?? '').toString(),
                                false,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
        if (controller.friendsSubTab == 1) ...[
          if (friendReqs.isEmpty && outgoingReqs.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: colors.border, width: .5),
              ),
              child: Text(
                'لا توجد طلبات صداقة واردة أو مرسلة حالياً',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.muted, fontSize: 13),
              ),
            )
          else ...[
            if (friendReqs.isNotEmpty) ...[
              Text(
                'طلبات واردة (${friendReqs.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 8),
              ...friendReqs.map(
                (r) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border, width: .5),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colors.primarySoft,
                      child: Icon(
                        Icons.person_add_alt_1_rounded,
                        color: colors.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      (r['fromName'] ?? r['fromCode'] ?? '').toString(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      (r['fromCode'] ?? '').toString().toUpperCase(),
                      style: TextStyle(fontSize: 12, color: colors.muted),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'موافقة',
                          icon: Icon(
                            Icons.check_circle_rounded,
                            color: colors.ok,
                          ),
                          onPressed: () => handleFriendResp(
                            (r['fromCode'] ?? '').toString(),
                            true,
                          ),
                        ),
                        IconButton(
                          tooltip: 'رفض',
                          icon: Icon(Icons.cancel_rounded, color: colors.error),
                          onPressed: () => handleFriendResp(
                            (r['fromCode'] ?? '').toString(),
                            false,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (outgoingReqs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'طلبات مرسلة بانتظار الموافقة (${outgoingReqs.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 8),
              ...outgoingReqs.map(
                (r) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border, width: .5),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colors.bg,
                      child: Icon(
                        Icons.hourglass_top_rounded,
                        color: colors.muted,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      (r['toName'] ?? r['toCode'] ?? '').toString(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      (r['toCode'] ?? '').toString().toUpperCase(),
                      style: TextStyle(fontSize: 12, color: colors.muted),
                    ),
                    trailing: TextButton(
                      onPressed: () => action('friends/cancel', r['toCode']),
                      child: const Text('إلغاء الطلب'),
                    ),
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
        ],
        if (incoming.isNotEmpty) ...[
          Text(
            'دعوات واردة',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 8),
          ...incoming.map((c) {
            final qCnt = c.questionCount > 0
                ? c.questionCount
                : c.questions.length;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: colors.primary, width: 1.4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: colors.primarySoft,
                        child: Text(
                          c.fromName.isNotEmpty ? c.fromName[0] : '؟',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: colors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${c.fromName} يتحداك',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            Text(
                              qCnt > 0
                                  ? '${c.quizTitle} · $qCnt سؤال · ${c.mins} د'
                                  : c.quizTitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.muted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (c.expiresAt != null)
                        StatusTag(
                          '${((c.expiresAt! - nowMs) / 60000).ceil().clamp(1, 5)} د',
                          tone: TagTone.orange,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => onRespondChallenge(c, true),
                          child: const Text('قبول التحدي'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => onRespondChallenge(c, false),
                        child: const Text('رفض'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.border, width: .5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'إضافة صديق',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'أدخل كود صديقك لإضافته وتحديه في أي وقت.',
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        controller: friendCodeController,
                        decoration: InputDecoration(
                          hintText: 'g_123456',
                          filled: true,
                          fillColor: colors.bg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: onAddFriend,
                    child: const Text('إضافة'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'الأصدقاء (${controller.friends.length})',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 8),
        if (controller.friends.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border, width: .5),
            ),
            child: Center(
              child: Text(
                'لا يوجد أصدقاء مضافون بعد',
                style: TextStyle(color: colors.muted),
              ),
            ),
          )
        else
          ...controller.friends.map((f) {
            final code = (f['code'] ?? '').toString();
            final name = (f['name'] ?? code).toString();
            final prov = (f['prov'] ?? '').toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border, width: .5),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: colors.primarySoft,
                    child: Text(
                      name.isNotEmpty ? name[0] : '؟',
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: colors.text,
                          ),
                        ),
                        if (prov.isNotEmpty)
                          Text(
                            prov,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (path) => action(path, code),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'study/friend',
                        child: Text('منافسة ساعات الدراسة'),
                      ),
                      PopupMenuItem(
                        value: 'friends/remove',
                        child: Text('إلغاء الصداقة'),
                      ),
                    ],
                  ),
                  ElevatedButton(
                    onPressed: () => onChallengeFriend(code, name),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'تحدّي',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            );
          }),
        if (recentDuels.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'آخر المبارزات',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 8),
          ...recentDuels.map((c) {
            final amFrom = c.fromCode.toLowerCase() == meLow;
            final rival = amFrom ? c.toName : c.fromName;
            final myScore = amFrom ? c.fromScore : c.toScore;
            final rivalScore = amFrom ? c.toScore : c.fromScore;
            final done = c.winnerCode.isNotEmpty;
            final won = done && c.winnerCode.toLowerCase() == meLow;
            final draw = done && c.winnerCode == 'DRAW';
            final badgeText = !done
                ? (c.status == 'accepted' ? 'جارية' : 'بانتظار القبول')
                : (won ? 'فوز' : (draw ? 'تعادل' : 'خسارة'));
            final badgeTone = !done
                ? TagTone.orange
                : (won
                      ? TagTone.green
                      : (draw ? TagTone.primary : TagTone.red));
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border, width: .5),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ضد $rival',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          myScore != null || rivalScore != null
                              ? '${c.quizTitle} · أنت ${myScore ?? '—'} - ${rivalScore ?? '—'}'
                              : c.quizTitle,
                          style: TextStyle(fontSize: 11.5, color: colors.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  StatusTag(badgeText, tone: badgeTone),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _quizzes(BuildContext context) {
    final serverOnly = controller.quizzes
        .where((q) => !LocalBankExporter.isLocalQuizId(q.id))
        .toList();
    final shownQuizzes = serverOnly.isNotEmpty
        ? serverOnly
        : controller.quizzes.take(12).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        if (!isManager) const TribeEntry(),
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.primary.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.account_tree_rounded,
                  color: colors.primary,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مخطط البطولات الكبرى (فردي · ثنائي · رباعي)',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'شاهد شجرة المجموعات وربع ونصف النهائي والفرق المشطوبة بتوقيتات المدير',
                      style: TextStyle(color: colors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const TournamentBracketScreen(),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'الشجرة',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colors.danger.withValues(alpha: 0.45),
                  ),
                ),
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BossRaidScreen()),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'غارات الفصول ⚔️',
                        style: TextStyle(
                          color: colors.text,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'إسقاط زعيم الفصل بالمنهج',
                        style: TextStyle(color: colors.muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colors.warning.withValues(alpha: 0.45),
                  ),
                ),
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const Blitz100sScreen()),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تحدي 100 ثانية ⚡',
                        style: TextStyle(
                          color: colors.text,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '+5 للصحيح و -5 للخطأ',
                        style: TextStyle(color: colors.muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.primary.withValues(alpha: 0.45)),
          ),
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ConquestMapScreen()),
            ),
            child: Row(
              children: [
                Icon(Icons.map_rounded, color: colors.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'غزو خريطة العراق — احتلال المحافظات 🗺️⚔️',
                        style: TextStyle(
                          color: colors.text,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'هاجم المحافظات علمياً أو دافع عن محافظتك وسيطر على الخريطة',
                        style: TextStyle(color: colors.muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: colors.muted,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
        // بطاقة اختبار مخصّص مختصرة وبسيطة تفتح نافذة الإعداد عند الطلب
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.border, width: .5),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.tune_rounded, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اختبار مخصّص سريع',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'اختر المادة والموضوع و10–20 سؤالاً',
                      style: TextStyle(fontSize: 12, color: colors.muted),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  final picked = await showChallengeSetupSheet(
                    context: context,
                    colors: colors,
                    serverQuizzes: const [],
                    opponentName: 'نفسك (اختبار سريع)',
                    isRandom: false,
                  );
                  if (picked != null) {
                    await onPlayQuiz(picked);
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('إعداد'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const MillionScreen())),
          icon: const Icon(Icons.emoji_events),
          label: const Text('طريق المليون'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => controller.selectTab(3),
          icon: const Icon(Icons.leaderboard_outlined),
          label: const Text('أفضل 20'),
        ),
        const SizedBox(height: 12),
        if (isManager) ...[
          ElevatedButton.icon(
            onPressed: onCreateQuiz,
            icon: const Icon(Icons.add_circle_outline_rounded),
            label: const Text('إنشاء بطولة أونلاين جديدة'),
          ),
          const SizedBox(height: 12),
        ],
        if (shownQuizzes.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colors.border, width: .5),
            ),
            child: Center(
              child: Text(
                'لا توجد بطولات حالياً',
                style: TextStyle(color: colors.muted),
              ),
            ),
          )
        else
          ...shownQuizzes.map((quiz) {
            final status = quiz.statusAt(nowMs);
            final open = status == 'open';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: open
                      ? colors.ok.withValues(alpha: 0.45)
                      : colors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: open ? colors.okBg : colors.primarySoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.emoji_events_outlined,
                          color: open ? colors.ok : colors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              quiz.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: colors.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${quiz.questions.length} سؤال · ${quiz.mins} دقيقة · ${Formatters.formatDateTime(quiz.start)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusTag(
                        open
                            ? 'مباشرة'
                            : (status == 'up' ? 'قريباً' : 'منتهية'),
                        tone: open
                            ? TagTone.green
                            : (status == 'up'
                                  ? TagTone.orange
                                  : TagTone.neutral),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (open && quiz.myScore == null)
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => onPlayQuiz(quiz),
                            child: const Text('دخول البطولة'),
                          ),
                        )
                      else if (quiz.myScore != null)
                        Expanded(
                          child: StatusTag(
                            'درجتك: ${quiz.myScore}',
                            tone: TagTone.green,
                          ),
                        ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => onShowLeaderboard(quiz),
                        child: const Text('المتصدرون'),
                      ),
                      if (isManager && onDeleteQuiz != null) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'حذف البطولة',
                          onPressed: () => onDeleteQuiz!(quiz),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: colors.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _SubSegment extends StatelessWidget {
  const _SubSegment({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: selected ? colors.onPrimary : colors.text,
            ),
          ),
        ),
      ),
    );
  }
}
