import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';

class StudentHomeHub extends StatelessWidget {
  const StudentHomeHub({super.key, required this.onOpenTab});

  final void Function(String tabKey) onOpenTab;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final user = context.watch<AuthProvider>().user;
    final firstName = (user?.name ?? 'بطل السادس').split(' ').first;

    final cards = [
      _HubItem(
        keyName: 'min',
        title: 'الوزاريات',
        subtitle: '2015–2026 + مولد الأوراق',
        icon: Icons.verified_rounded,
        accent: const Color(0xFF2563EB),
      ),
      _HubItem(
        keyName: 'sr',
        title: 'غرفة الدراسة',
        subtitle: 'عداد · 1v1 · أصدقاء',
        icon: Icons.timer_rounded,
        accent: const Color(0xFF0D9488),
      ),
      _HubItem(
        keyName: 'sch',
        title: 'نظّم جدولي',
        subtitle: 'جدول ذكي + عواميد',
        icon: Icons.calendar_month_rounded,
        accent: const Color(0xFFF59E0B),
      ),
      _HubItem(
        keyName: 'qa',
        title: 'بنك الأسئلة',
        subtitle: 'سؤال وجواب وتحدي',
        icon: Icons.menu_book_rounded,
        accent: const Color(0xFF7C3AED),
      ),
      _HubItem(
        keyName: 'qz',
        title: 'المسابقات',
        subtitle: 'نقاط وتحدي أونلاين 🏆',
        icon: Icons.emoji_events_rounded,
        accent: const Color(0xFFE11D48),
      ),
      _HubItem(
        keyName: 'ex',
        title: 'الامتحانات',
        subtitle: 'امتحاناتك ودرجاتك',
        icon: Icons.fact_check_rounded,
        accent: const Color(0xFF4F46E5),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // ─── بطاقة الترحيب السريعة ───
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: c.heroGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: c.primary.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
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
                          'أهلاً يا $firstName 👋',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'كل أدوات تفوّقك في السادس الإعدادي بلمسة واحدة.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () => onOpenTab('ai'),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.mic_rounded, color: c.primary, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'اسأل مدرّسك الصوتي الذكي الآن…',
                          style: TextStyle(
                            color: c.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded,
                          size: 15, color: c.primary),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Text(
          'اختر وجهتك بلمسة واحدة',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: c.text,
          ),
        ),
        const SizedBox(height: 10),

        // ─── شبكة البطاقات البسيطة ───
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.24,
          ),
          itemBuilder: (context, i) {
            final item = cards[i];
            return _HubTile(
              item: item,
              colors: c,
              onTap: () => onOpenTab(item.keyName),
            );
          },
        ),
      ],
    );
  }
}

class _HubItem {
  final String keyName;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _HubItem({
    required this.keyName,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.item,
    required this.colors,
    required this.onTap,
  });

  final _HubItem item;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: item.accent.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: item.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.icon, color: item.accent, size: 24),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
