import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/navigation/app_nav.dart';
import '../core/theme/theme_provider.dart';
import '../screens/subscription/subscription_lock_screen.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = context.watch<AuthProvider>().user;
    final newsUnread = context.watch<ChatProvider>().newsUnread;

    final name = user?.name ?? '';
    final initial = name.trim().isNotEmpty ? name.trim().characters.first : '؟';
    final sub =
        [title, if ((user?.gname ?? '').isNotEmpty) user!.gname].join(' • ');

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 10,
        16,
        12,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(
          bottom: BorderSide(color: c.border.withValues(alpha: 0.85)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [c.primary, c.primary.withValues(alpha: 0.78)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                color: c.onPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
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
                        name.isNotEmpty ? name : 'أهلاً بك',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: c.text,
                          height: 1.2,
                        ),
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
                            color: user.isSubscriptionActive ? c.okBg : c.noBg,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            user.subStatus == 'trial'
                                ? 'تجربة 3 ساعات'
                                : (user.isSubscriptionActive
                                    ? 'مشترك'
                                    : 'تفعيل الاشتراك'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: user.isSubscriptionActive ? c.ok : c.no,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.muted,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          _HeaderIconBtn(
            icon: isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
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
                  top: -4,
                  left: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    constraints:
                        const BoxConstraints(minWidth: 18, minHeight: 18),
                    decoration: BoxDecoration(
                      color: c.error,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: c.surface, width: 1.5),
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
    return Material(
      color: c.bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 19, color: c.text),
          ),
        ),
      ),
    );
  }
}
