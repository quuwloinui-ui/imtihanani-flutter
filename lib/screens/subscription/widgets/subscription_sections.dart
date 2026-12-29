import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/status_tag.dart';

class SubscriptionStatusBanner extends StatelessWidget {
  const SubscriptionStatusBanner({
    super.key,
    required this.colors,
    required this.isActive,
    required this.code,
  });

  final AppThemeColors colors;
  final bool isActive;
  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isActive
              ? [
                  colors.ok.withValues(alpha: 0.18),
                  colors.primary.withValues(alpha: 0.12),
                ]
              : [
                  colors.primary.withValues(alpha: 0.16),
                  colors.error.withValues(alpha: 0.12),
                ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isActive
              ? colors.ok.withValues(alpha: 0.4)
              : colors.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: isActive ? colors.okBg : colors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isActive ? Icons.verified_rounded : Icons.lock_clock_rounded,
              size: 34,
              color: isActive ? colors.ok : colors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isActive
                ? (AppConfig.isPlayBuild ? 'حسابك فعّال' : 'اشتراكك فعّال')
                : 'انتهت فترة التجربة (3 ساعات)',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: colors.text,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            AppConfig.isPlayBuild
                ? (isActive
                      ? 'حسابك مفعّل ويمكنك استخدام جميع مميزات التطبيق.'
                      : 'حسابك مسجّل بشكل طبيعي، لكن المميزات مقفلة حالياً. يرجى مراجعة الإدارة لتفعيل حسابك.')
                : (isActive
                      ? 'يمكنك تجديد اشتراكك الشهري في أي وقت أو متابعة حالة حسابك.'
                      : 'حسابك مسجّل بشكل طبيعي، لكن جميع المميزات مقفلة حالياً. فعّل اشتراكك الشهري (30 يوماً) لفتح الامتحانات، المسابقات، الملازم، والمساعد الذكي.'),
            style: TextStyle(fontSize: 13.5, color: colors.muted, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'كود حسابك الخاص',
                        style: TextStyle(fontSize: 11.5, color: colors.muted),
                      ),
                      SelectableText(
                        code,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: colors.primary,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: code));
                    showAppToast(context, 'تم نسخ الكود');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('نسخ'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SubscriptionMethodChip extends StatelessWidget {
  const SubscriptionMethodChip({
    super.key,
    required this.colors,
    required this.selected,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final AppThemeColors colors;
  final bool selected;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? colors.primary : colors.border,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? colors.onPrimary : colors.primary,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? colors.onPrimary : colors.text,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SubscriptionRequestsList extends StatelessWidget {
  const SubscriptionRequestsList({
    super.key,
    required this.colors,
    required this.requests,
  });

  final AppThemeColors colors;
  final List<Map<String, dynamic>> requests;

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          'آخر طلبات التفعيل',
          style: TextStyle(fontWeight: FontWeight.w700, color: colors.text),
        ),
        const SizedBox(height: 8),
        ...requests.map((r) {
          final st = (r['status'] ?? 'pending').toString();
          final ok = st == 'approved';
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(
                ok ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                color: ok ? colors.ok : colors.warn,
              ),
              title: Text(
                'طريقة الدفع: ${r['method']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('الاسم: ${r['fullName']}'),
              trailing: StatusTag(
                ok ? 'مفعّل' : 'قيد المراجعة',
                tone: ok ? TagTone.green : TagTone.orange,
              ),
            ),
          );
        }),
      ],
    );
  }
}
