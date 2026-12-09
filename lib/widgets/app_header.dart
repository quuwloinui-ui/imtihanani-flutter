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
    final user = context.watch<AuthProvider>().user;
    final newsUnread = context.watch<ChatProvider>().newsUnread;

    final name = user?.name ?? '';
    final initial = name.trim().isNotEmpty ? name.trim().characters.first : '؟';
    final sub =
        [title, if ((user?.gname ?? '').isNotEmpty) user!.gname].join(' · ');

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 14,
        16,
        16,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.primarySoft, c.surface],
        ),
        border: Border(bottom: BorderSide(color: c.border)),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [c.primary, c.primary.withValues(alpha: 0.72)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: c.primary.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                color: c.onPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('أهلاً بك',
                    style: TextStyle(fontSize: 12, color: c.muted)),
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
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
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => AppNav.push(
                          context,
                          const SubscriptionLockScreen(embedded: false),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: user.isSubscriptionActive ? c.okBg : c.noBg,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            user.subStatus == 'trial'
                                ? 'تجربة 3 ساعات · تجديد'
                                : (user.isSubscriptionActive
                                    ? 'مشترك · تجديد'
                                    : 'مقفول · تفعيل'),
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
              ],
            ),
          ),
          _HeaderIconBtn(
            icon: Icons.wb_sunny_outlined,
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
    return Material(
      color: c.bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.border),
          ),
          child: Icon(icon, size: 22, color: c.text),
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
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.primarySoft, c.surface],
        ),
        border: Border(bottom: BorderSide(color: c.border)),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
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
