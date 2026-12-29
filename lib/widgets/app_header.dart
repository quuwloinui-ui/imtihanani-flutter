import 'package:material_ui/material_ui.dart';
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

  final VoidCallback? onArenaBack;

  const AppHeader({
    super.key,
    required this.title,
    required this.onOpenChat,
    this.onArenaBack,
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
    final name =
        (user != null &&
            user.role == 'student' &&
            radar != null &&
            rawName.isNotEmpty)
        ? radar.formatDisplayName(rawName)
        : rawName;
    final home = title == 'الرئيسية' && user?.role == 'student';
    final now = DateTime.now();
    const week = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const months = [
      'كانون الثاني',
      'شباط',
      'آذار',
      'نيسان',
      'أيار',
      'حزيران',
      'تموز',
      'آب',
      'أيلول',
      'تشرين الأول',
      'تشرين الثاني',
      'كانون الأول',
    ];
    final date =
        '${week[now.weekday - 1]}، ${now.day} ${months[now.month - 1]}';
    final sub = [
      name.isEmpty ? 'أهلاً بك' : name,
      if ((user?.gname ?? '').isNotEmpty) user!.gname,
    ].join(' · ');

    // Give student identity its own width, independent of the action buttons.
    final separateIdentity = !home && user?.role == 'student';
    final compact = separateIdentity && MediaQuery.sizeOf(context).width < 380;
    final identity = Row(
      children: [
        Flexible(
          child: Text(
            home ? date : sub,
            style: TextStyle(
              fontSize: 12.5,
              height: separateIdentity ? 1.9 : null,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
            maxLines: separateIdentity ? (compact ? 2 : null) : 1,
            softWrap: true,
            overflow: separateIdentity && !compact
                ? TextOverflow.clip
                : TextOverflow.ellipsis,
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
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: user.isSubscriptionActive ? c.goldSoft : c.noBg,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                user.subStatus == 'trial'
                    ? 'تجربة 3 ساعات'
                    : (user.isSubscriptionActive ? 'مشترك' : 'مقفول · تفعيل'),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: user.isSubscriptionActive ? c.text : c.no,
                ),
              ),
            ),
          ),
        ],
      ],
    );
    final arena = onArenaBack != null;
    final toolbar = Row(
      children: [
        if (arena)
          IconButton(
            tooltip: 'الرجوع للرئيسية',
            onPressed: onArenaBack,
            icon: Icon(Icons.arrow_back_rounded, color: c.text, size: 23),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!separateIdentity) identity,
              if (arena)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: c.text,
                    ),
                  ),
                )
              else
                Text(
                  home ? 'مرحباً، ${rawName.trim().split(' ').first}' : title,
                  style: TextStyle(
                    fontSize: title.length > 14 ? 19 : 27,
                    fontWeight: FontWeight.w900,
                    color: c.text,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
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
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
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
        const SizedBox(width: 8),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: user != null
              ? () => ProfileSetupSheet.show(context, mandatory: false)
              : null,
          child: UserAvatarBadge(
            name: name,
            avatar: user?.avatar ?? '',
            size: 44,
            radius: 23,
          ),
        ),
      ],
    );
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + (arena ? 8 : 18),
        16,
        arena ? 4 : 12,
      ),
      color: c.bg,
      child: separateIdentity
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [identity, const SizedBox(height: 5), toolbar],
            )
          : toolbar,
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
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: c.shadows,
          ),
          child: Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(99),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(icon, size: 21, color: c.text),
              ),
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
        MediaQuery.of(context).padding.top + 18,
        16,
        12,
      ),
      color: c.bg,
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
                fontSize: 22,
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
