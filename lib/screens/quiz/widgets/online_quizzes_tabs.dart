import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';
import '../online_quizzes_controller.dart';
import '../tribes/tribe_screen.dart';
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

  Widget _section(String title) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            color: colors.text,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      TextButton.icon(
        onPressed: () => controller.selectTab(3),
        icon: const Icon(Icons.leaderboard_outlined, size: 17),
        label: const Text(
          'أفضل 20',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          foregroundColor: colors.primary,
        ),
      ),
    ],
  );

  Widget _player(BuildContext context, {bool summary = false}) {
    final rank = controller.monthlyLeaderboard?['myRank'];
    final score = controller.monthlyLeaderboard?['myScore'];
    final code = myCode.toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: colors.panel(),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.badge_outlined, color: colors.muted, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  myProvince.isEmpty ? 'كود اللاعب' : myProvince,
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              if (code.isNotEmpty)
                Flexible(
                  child: TextButton.icon(
                    onPressed: () async {
                      try {
                        await Clipboard.setData(ClipboardData(text: code));
                        if (context.mounted) {
                          showAppToast(context, 'تم نسخ كودك');
                        }
                      } catch (_) {
                        if (context.mounted) {
                          showAppToast(
                            context,
                            'تعذّر نسخ الكود',
                            isError: true,
                          );
                        }
                      }
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      foregroundColor: colors.primary,
                    ),
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 16,
                      semanticLabel: 'نسخ كودي',
                    ),
                    label: Text(
                      code,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
            ],
          ),
          if (summary) ...[
            Divider(height: 1, thickness: .5, color: colors.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _stat(
                    'بطولات متاحة',
                    '${controller.quizzes.where((q) => q.statusAt(nowMs) == 'open').length}',
                  ),
                  _stat('الأصدقاء', '${controller.friends.length}'),
                  if (rank is num && rank > 0)
                    _stat('الترتيب', '#$rank')
                  else
                    _stat('نقاط الشهر', '${score ?? '—'}'),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: colors.text,
            fontWeight: FontWeight.w900,
            fontSize: 17,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.muted,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );

  Widget _random(BuildContext context) => ListView(
    key: const PageStorageKey('arena-random'),
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
    children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: colors.panel(featured: true),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مبارزة عشوائية 1 ضد 1',
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.6,
                          fontWeight: FontWeight.w900,
                          color: colors.text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'اختر المادة وعدد الأسئلة ونافس طالباً من العراق.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ExcludeSemantics(
                  child: CustomPaint(
                    painter: _RadarArt(colors.primary, colors.accent),
                    size: Size.square(
                      MediaQuery.sizeOf(context).width < 360 ? 72 : 94,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onStartRandom,
              icon: const Icon(Icons.search_rounded, size: 21),
              label: const Text('ابحث عن منافس'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.text,
                foregroundColor: colors.surface,
                minimumSize: const Size(0, 48),
                visualDensity: VisualDensity.standard,
                shape: const StadiumBorder(),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      _section('طرق اللعب'),
      _surface(
        Column(
          children: [
            _playRow(
              Icons.local_fire_department_outlined,
              colors.warn,
              'الباتل رويال الوزاري',
              isManager
                  ? 'إدارة التصفيات • حتى 500 طالب'
                  : 'تصفيات جماعية • حتى 500 طالب',
              () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BattleRoyaleScreen()),
              ),
            ),
            Divider(
              height: 1,
              thickness: .5,
              color: colors.line,
              indent: 64,
              endIndent: 16,
            ),
            _playRow(
              Icons.school_outlined,
              colors.accent,
              'تدريب فردي',
              'اختبر نفسك قبل المبارزة',
              onSelfTest,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _player(context, summary: true),
    ],
  );

  Widget _surface(Widget child) => DecoratedBox(
    decoration: colors.panel(),
    child: Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );

  Widget _playRow(
    IconData icon,
    Color tint,
    String title,
    String description,
    VoidCallback action,
  ) => InkWell(
    onTap: action,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          colors.tileIcon(icon, tint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colors.text,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_left_rounded, color: colors.faint, size: 22),
        ],
      ),
    ),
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
                ? 'تم قبول الصداقة! يمكنكما التحدي الآن'
                : 'تم رفض طلب الصداقة',
          );
        }
      } catch (e) {
        if (context.mounted) showAppToast(context, e.toString(), isError: true);
      }
    }

    return ListView(
      key: const PageStorageKey('arena-duels'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        _player(context),
        const SizedBox(height: 12),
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
          ...controller.visibleFriends.map((f) {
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
        if (controller.hasMoreFriends)
          TextButton(
            onPressed: controller.showMoreFriends,
            child: const Text('عرض المزيد من الأصدقاء'),
          ),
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

  Widget _modes(BuildContext context) {
    void open(Widget screen) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    }

    final modes = <(String, IconData, Color, VoidCallback)>[
      (
        'شجرة البطولة',
        Icons.account_tree_outlined,
        colors.primary,
        () => open(const TournamentBracketScreen()),
      ),
      (
        'غارات الفصول',
        Icons.local_fire_department_outlined,
        colors.no,
        () => open(const BossRaidScreen()),
      ),
      (
        'تحدي 100 ثانية',
        Icons.bolt_rounded,
        colors.warn,
        () => open(const Blitz100sScreen()),
      ),
      (
        'حرب المحافظات',
        Icons.map_outlined,
        colors.ok,
        () => open(const ConquestMapScreen()),
      ),
      (
        'اختبار مخصّص',
        Icons.tune_rounded,
        colors.files,
        () async {
          final picked = await showChallengeSetupSheet(
            context: context,
            colors: colors,
            serverQuizzes: const [],
            solo: true,
            isRandom: false,
          );
          if (picked != null && context.mounted) await onPlayQuiz(picked);
        },
      ),
      (
        'طريق المليون',
        Icons.diamond_outlined,
        colors.accent,
        () => open(const MillionScreen()),
      ),
    ];

    // Let the captions set each row's height, even with enlarged Arabic text.
    return _surface(
      LayoutBuilder(
        builder: (context, bounds) {
          final width =
              bounds.maxWidth /
              MediaQuery.textScalerOf(context).scale(12.5) *
              12.5;
          final columns = width >= 660
              ? 6
              : width >= 306
              ? 3
              : 2;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.top,
              children: [
                for (var start = 0; start < modes.length; start += columns)
                  TableRow(
                    children: [
                      for (final (label, icon, tint, action)
                          in modes.skip(start).take(columns))
                        Semantics(
                          button: true,
                          child: InkWell(
                            onTap: action,
                            borderRadius: BorderRadius.circular(18),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 2,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(15),
                                      color: tint.withValues(
                                        alpha: colors.oled ? .20 : .11,
                                      ),
                                    ),
                                    child: Icon(icon, size: 25, color: tint),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                      height: 1.55,
                                      color: colors.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _quizzes(BuildContext context) {
    final live = <OnlineQuizModel>[];
    final upcoming = <OnlineQuizModel>[];
    final past = <OnlineQuizModel>[];
    for (final quiz in controller.quizzes) {
      switch (quiz.statusAt(nowMs)) {
        case 'open':
          live.add(quiz);
        case 'up':
          upcoming.add(quiz);
        default:
          past.add(quiz);
      }
    }

    return CustomScrollView(
      key: const PageStorageKey('arena-tournaments'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverList.list(
            children: [
              if (!isManager) const TribeEntry() else const TribeAdminEntry(),
              const SizedBox(height: 14),
              _modes(context),
              const SizedBox(height: 12),
              _section('جدول البطولات'),
              if (isManager) ...[
                FilledButton.icon(
                  onPressed: onCreateQuiz,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('إنشاء بطولة أونلاين جديدة'),
                ),
                const SizedBox(height: 10),
              ],
              if (controller.quizzes.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: colors.panel(),
                  child: Text(
                    controller.loading
                        ? 'جارٍ تحديث البطولات…'
                        : 'لا توجد بطولات حالياً',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (live.isNotEmpty) _events(live, 'open'),
        if (upcoming.isNotEmpty) _events(upcoming, 'up'),
        if (past.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                live.isEmpty && upcoming.isEmpty ? 0 : 8,
                18,
                10,
              ),
              child: Text(
                'بطولات منتهية (${past.length})',
                style: TextStyle(
                  color: colors.muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          _events(past, 'end'),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 36)),
      ],
    );
  }

  Widget _events(List<OnlineQuizModel> quizzes, String status) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    sliver: SliverList.builder(
      itemCount: quizzes.length,
      itemBuilder: (context, i) {
        final quiz = quizzes[i];
        final archived = status == 'end';
        final live = status == 'open';
        final enter = live && quiz.myScore == null;
        final tint = live ? colors.ok : colors.primary;
        final leading = i == 0 || !archived;
        final trailing = i == quizzes.length - 1 || !archived;
        const curve = Radius.circular(22);
        final shape = BorderRadius.vertical(
          top: leading ? curve : Radius.zero,
          bottom: trailing ? curve : Radius.zero,
        );
        return Padding(
          key: ValueKey(quiz.id),
          padding: EdgeInsets.only(bottom: trailing ? 12 : 0),
          child: Material(
            color: colors.surface,
            borderRadius: shape,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                if (!leading)
                  Divider(
                    height: 1,
                    thickness: .5,
                    indent: 16,
                    endIndent: 16,
                    color: colors.line,
                  ),
                InkWell(
                  onTap: () => onShowLeaderboard(quiz),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      10,
                      archived ? 12 : 16,
                      16,
                      archived ? 12 : 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!archived) ...[
                                Row(
                                  children: [
                                    Icon(
                                      live
                                          ? Icons.circle
                                          : Icons.schedule_rounded,
                                      size: live ? 8 : 16,
                                      color: tint,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      live ? 'مباشرة' : 'قريباً',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: live && !colors.oled
                                            ? const Color(0xff147641)
                                            : tint,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                              ],
                              Text(
                                quiz.title,
                                style: TextStyle(
                                  color: colors.text,
                                  fontSize: archived ? 14 : 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (quiz.start > 0)
                                Text(
                                  Formatters.formatDateTime(quiz.start),
                                  style: TextStyle(
                                    color: colors.muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              if (archived)
                                Text(
                                  '${quiz.questionCount} سؤال · ${quiz.mins} دقيقة',
                                  style: TextStyle(
                                    color: colors.muted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              if (quiz.myScore != null && !archived)
                                Text(
                                  'درجتك: ${quiz.myScore}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.text,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (archived && quiz.myScore != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              children: [
                                Text(
                                  'درجتك',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.muted,
                                  ),
                                ),
                                Text(
                                  '${quiz.myScore}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: colors.text,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        IconButton(
                          onPressed: () => onShowLeaderboard(quiz),
                          tooltip: 'المتصدرون',
                          icon: Icon(
                            Icons.leaderboard_outlined,
                            color: archived ? colors.muted : colors.primary,
                            size: 22,
                          ),
                        ),
                        if (isManager && onDeleteQuiz != null)
                          IconButton(
                            tooltip: 'حذف البطولة',
                            onPressed: () => onDeleteQuiz!(quiz),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 21,
                              color: colors.no,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (!archived)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 16, 14),
                    child: Row(
                      children: [
                        Expanded(child: _details(quiz)),
                        if (enter) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: FilledButton(
                                onPressed: () => onPlayQuiz(quiz),
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.text,
                                  foregroundColor: colors.surface,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 15,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(0, 48),
                                  visualDensity: VisualDensity.standard,
                                  shape: const StadiumBorder(),
                                ),
                                child: const Text(
                                  'دخول البطولة',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _details(OnlineQuizModel quiz) => Wrap(
    spacing: 12,
    runSpacing: 4,
    children: [
      for (final (icon, label) in [
        (Icons.quiz_outlined, '${quiz.questionCount} سؤال'),
        (Icons.timer_outlined, '${quiz.mins} دقيقة'),
      ])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: colors.muted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: colors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
    ],
  );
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
          color: selected ? colors.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: selected ? colors.primary : colors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarArt extends CustomPainter {
  const _RadarArt(this.tint, this.accent);
  final Color tint, accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    const origin = Offset(50, 50);
    final paint = Paint()..color = tint.withValues(alpha: .08);
    canvas.drawCircle(origin, 48, paint);
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = tint.withValues(alpha: .30);
    for (final radius in [17.0, 32.0, 47.0]) {
      canvas.drawCircle(origin, radius, paint);
    }
    const area = Rect.fromLTWH(3, 3, 94, 94);
    canvas.drawArc(
      area,
      -2.38,
      1.5,
      true,
      Paint()
        ..shader = SweepGradient(
          startAngle: 3.90,
          endAngle: 5.41,
          colors: [tint.withValues(alpha: .01), tint.withValues(alpha: .4)],
        ).createShader(area),
    );
    canvas.drawLine(
      origin,
      const Offset(80, 14),
      paint
        ..color = tint
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    paint.style = PaintingStyle.fill;
    for (final (point, color) in [
      (origin, tint),
      (const Offset(23, 33), accent),
      (const Offset(72, 73), accent),
    ]) {
      canvas.drawCircle(point, 9, paint..color = color.withValues(alpha: .17));
      canvas.drawCircle(point, 4.5, paint..color = color);
    }
  }

  @override
  bool shouldRepaint(_RadarArt old) => old.tint != tint || old.accent != accent;
}
