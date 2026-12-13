import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/navigation/app_nav.dart';
import '../core/theme/theme_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/dream_radar_provider.dart';
import '../screens/account/profile_setup_sheet.dart';
import '../screens/subscription/subscription_lock_screen.dart';

class AppHeader extends StatelessWidget {
  final String title;
  final VoidCallback onOpenChat;

  const AppHeader({
    super.key,
    required this.title,
    required this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final c = themeProv.colors(context);
    final user = context.watch<AuthProvider>().user;
    final newsUnread = context.watch<ChatProvider>().newsUnread;

    DreamRadarProvider? radar;
    try {
      radar = context.watch<DreamRadarProvider>();
    } catch (_) {
      radar = null;
    }
    final rawName = user?.name ?? '';
    final name = (user != null &&
            user.role == 'student' &&
            radar != null &&
            rawName.isNotEmpty)
        ? radar.formatDisplayName(rawName)
        : rawName;
    final sub =
        [title, if ((user?.gname ?? '').isNotEmpty) user!.gname].join(' · ');

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 10,
        16,
        12,
      ),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.94),
        border: Border(
          bottom: BorderSide(color: c.border.withValues(alpha: 0.35)),
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: user != null
                ? () => ProfileSetupSheet.show(context, mandatory: false)
                : null,
            child: UserAvatarBadge(
              name: name,
              avatar: user?.avatar ?? '',
              size: 46,
              radius: 15,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'أهلاً بك' : name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        sub,
                        style: TextStyle(fontSize: 12, color: c.muted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (user != null && user.role == 'student') ...[
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => AppNav.push(
                          context,
                          const SubscriptionLockScreen(embedded: false),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: user.isSubscriptionActive
                                ? c.goldSoft
                                : c.noBg,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: (user.isSubscriptionActive
                                      ? c.gold
                                      : c.no)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            user.subStatus == 'trial'
                                ? 'تجربة 3 ساعات'
                                : (user.isSubscriptionActive
                                    ? 'مشترك ✦'
                                    : 'مقفول · تفعيل'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: user.isSubscriptionActive ? c.gold : c.no,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          _HeaderIconBtn(
            icon: themeProv.isDark(context)
                ? Icons.wb_sunny_outlined
                : Icons.nightlight_round,
            tooltip: 'تبديل الوضع',
            onTap: () => themeProv.toggleDarkLight(context),
          ),
          const SizedBox(width: 8),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _HeaderIconBtn(
                icon: Icons.notifications_none_rounded,
                tooltip: 'الدردشة والتبليغات',
                onTap: onOpenChat,
              ),
              if (newsUnread > 0)
                Positioned(
                  top: -5,
                  left: -5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    constraints:
                        const BoxConstraints(minWidth: 18, minHeight: 18),
                    decoration: BoxDecoration(
                      color: c.error,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      newsUnread > 9 ? '9+' : newsUnread.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: c.primarySoft.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, size: 19, color: c.text.withValues(alpha: 0.88)),
            ),
          ),
        ),
      ),
    );
  }
}

class SubPageHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;

  const SubPageHeader({super.key, required this.title, this.actions});

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 10,
        16,
        12,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          _HeaderIconBtn(
            icon: Icons.chevron_left_rounded,
            tooltip: 'رجوع',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}
