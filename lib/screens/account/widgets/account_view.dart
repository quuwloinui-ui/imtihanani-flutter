import '../../../widgets/admin_contacts.dart';
import '../../../core/config/app_config.dart';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/navigation/app_nav.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/help_guide_sheet.dart';
import '../../../widgets/status_tag.dart';
import '../../../widgets/theme_mixer_sheet.dart';
import '../../student/student_exam_detail_screen.dart';
import '../../subscription/subscription_lock_screen.dart';
import '../account_controller.dart';
import '../profile_setup_sheet.dart';
import 'account_sections.dart';
import '../../achievements/achievements_screen.dart';
import '../../student/dream_radar_screen.dart';
import 'notification_options.dart';

class AccountView extends StatelessWidget {
  const AccountView({super.key, required this.controller});
  final AccountController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    final isStudent = user.role == 'student';
    final isFull = AppConstants.isFullAdmin(user.role);

    if (controller.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Keep the two actions on one line when their labels fit beside the SVGs.
    final helpButtonStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 18),
    );
    final graded =
        controller.exams
            .where((e) => controller.mine[e.id]?.graded == true)
            .toList()
          ..sort((a, b) => b.start.compareTo(a.start));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 132),
      children: [
        if (!isStudent)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'الدور: ${AppConstants.roleLabel(user.role)}',
                    style: TextStyle(color: c.muted),
                  ),
                  const SizedBox(height: 12),
                  if (AppConstants.isAdmin(user.role)) ...[
                    ElevatedButton.icon(
                      onPressed: () =>
                          controller.showSubscriptionRequests(context),
                      icon: const Icon(Icons.verified_user_outlined),
                      label: const Text('طلبات تفعيل الاشتراك'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  OutlinedButton(
                    onPressed: () => controller.logout(context),
                    child: const Text('تسجيل الخروج'),
                  ),
                ],
              ),
            ),
          )
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatarBadge(
                        name: user.name,
                        avatar: user.avatar,
                        size: 56,
                        radius: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'الاسم والبروفايل الشخصي',
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => ProfileSetupSheet.show(context),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('تعديل'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _infoRow(AppStrings.code, user.code.toUpperCase(), c),
                  _infoRow(AppStrings.governorate, user.prov, c),
                  _infoRow('هاتف ولي الأمر', user.pph, c),
                  _infoRow('هاتف الطالب', user.sph, c),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  c.tileIcon(
                    user.isSubscriptionActive
                        ? Icons.verified_rounded
                        : Icons.lock_clock_rounded,
                    user.isSubscriptionActive ? c.ok : c.no,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.subStatus == 'trial'
                              ? 'فترة التجربة المجانية (3 ساعات)'
                              : (user.isSubscriptionActive
                                    ? 'اشتراك شهري فعّال'
                                    : 'الاشتراك منتهي'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: user.isSubscriptionActive ? c.text : c.no,
                          ),
                        ),
                        if (user.subRemainingMs > 0)
                          Text(
                            user.subRemainingMs >= 86400000
                                ? 'متبقي ${(user.subRemainingMs / 86400000).ceil()} يوم'
                                : 'متبقي ${(user.subRemainingMs / 3600000).floor()} س و ${((user.subRemainingMs % 3600000) / 60000).floor()} د',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    onPressed: () async {
                      await AppNav.push(
                        context,
                        const SubscriptionLockScreen(embedded: false),
                      );
                      if (context.mounted) {
                        await controller.loadStudentAccount(context: context);
                      }
                    },
                    child: Text(
                      AppConfig.isPlayBuild
                          ? 'حالة الحساب'
                          : (user.isSubscriptionActive
                                ? 'تجديد'
                                : 'جدد اشتراكك'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: c.tileIcon(Icons.radar_rounded, c.primary),
                  title: const Text('رادار المعدّل'),
                  minTileHeight: 72,
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: c.faint,
                    size: 15,
                  ),
                  onTap: () => AppNav.push(context, const DreamRadarScreen()),
                ),
                const Divider(indent: 68, endIndent: 16),
                ListTile(
                  leading: c.tileIcon(Icons.workspace_premium_outlined, c.warn),
                  title: const Text('شارات الإنجازات'),
                  minTileHeight: 72,
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: c.faint,
                    size: 15,
                  ),
                  onTap: () => AppNav.push(
                    context,
                    Scaffold(
                      appBar: AppBar(title: const Text('شارات الإنجازات')),
                      body: const AchievementsScreen(),
                    ),
                  ),
                ),
                const Divider(indent: 68, endIndent: 16),
                NotificationOptions(key: ValueKey(user.code), user: user),
                if (!AppConfig.isPlayBuild) const AdminContacts(),
              ],
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoRow(AppStrings.group, user.gname, c),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('تليكرام', style: TextStyle(color: c.muted)),
                        StatusTag(
                          user.tg ? 'مربوط' : 'غير مربوط',
                          tone: user.tg ? TagTone.green : TagTone.red,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => controller.logout(context),
                          child: const Text('تسجيل الخروج'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => controller.deleteAccount(context),
                        style: TextButton.styleFrom(foregroundColor: c.error),
                        child: const Text('حذف الحساب'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (graded.isNotEmpty) buildAccountPerfCard(controller, graded, c),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Builder(
                    builder: (_) {
                      final avgPct = graded.isEmpty
                          ? 0
                          : (graded.fold<double>(0, (acc, e) {
                                      final mx = e.maxScore > 0
                                          ? e.maxScore
                                          : 1;
                                      return acc +
                                          (controller.mine[e.id]!.total /
                                              mx *
                                              100);
                                    }) /
                                    graded.length)
                                .round();
                      return Text(
                        'سجل الدرجات${graded.isNotEmpty ? " · المعدل $avgPct%" : ""}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  if (graded.isEmpty)
                    Text('لا توجد درجات بعد', style: TextStyle(color: c.muted))
                  else
                    ...graded.map((e) {
                      final s = controller.mine[e.id]!;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(e.title),
                        subtitle: Text(
                          Formatters.formatDateTime(e.start),
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                        trailing: StatusTag(
                          '${Formatters.formatNum(s.total)} / ${Formatters.formatNum(e.maxScore)}',
                          tone: TagTone.green,
                        ),
                        onTap: () => AppNav.push(
                          context,
                          StudentExamDetailScreen(exam: e),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
        if (isFull)
          Card(
            child: ExpansionTile(
              title: const Text(
                'تنظيف المنصة',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                Text(
                  'يحذف جميع الامتحانات وتسليمات الطلاب وصورهم وجميع حسابات الطلاب نهائياً. حسابات الإدارة والمصحّحين والمساعدين والمجموعات والأخبار تبقى. لا يمكن التراجع.',
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller.wipeCodeCtrl,
                  decoration: const InputDecoration(labelText: 'كود المدير'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller.wipePwCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'كلمة المرور'),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: controller.wiping
                      ? null
                      : () => controller.wipePlatform(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.error,
                    minimumSize: const Size(double.infinity, 46),
                  ),
                  child: const Text('مسح الامتحانات والطلاب'),
                ),
                if (controller.wipeStatus.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(controller.wipeStatus, style: TextStyle(color: c.muted)),
                ],
              ],
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _HelpLabel(
                  'المساعدة والمظهر',
                  svg: _HelpLabel.helpCircle,
                  size: 20,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      style: helpButtonStyle,
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => HelpGuideSheet(role: user.role),
                      ),
                      child: const _HelpLabel(
                        'كيف أستخدم التطبيق',
                        svg: _HelpLabel.bookOpen,
                      ),
                    ),
                    OutlinedButton(
                      style: helpButtonStyle,
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const ThemeMixerSheet(),
                      ),
                      child: const _HelpLabel(
                        'الألوان',
                        svg: _HelpLabel.palette,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoRow(String k, String v, dynamic c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: TextStyle(color: c.muted)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            v.isEmpty ? '—' : v,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _HelpLabel extends StatelessWidget {
  const _HelpLabel(this.label, {required this.svg, this.size = 18, this.style});

  final String label;
  final String svg;
  final double size;
  final TextStyle? style;

  static const helpCircle =
      '<circle cx="12" cy="12" r="10"/>'
      '<path d="M9 9a3 3 0 1 1 4.5 2.6Q12 12.4 12 14M12 17h.01"/>';
  static const bookOpen =
      '<path d="M12 6Q8 3 2 4.5v14Q8 17 12 20q4-3 10-1.5v-14Q16 3 12 6v14"/>';
  static const palette =
      '<path d="M12 2a10 10 0 0 0 0 20c2 0 2.7-1.7 1.7-3.2'
      'C12.6 17 13.8 15 16 15h1c3.1 0 5-2 5-5C22 5.6 17.3 2 12 2Z"/>'
      '<path stroke-width="3" d="M7 13h.01M8 8.5h.01M12.5 6.8h.01M17 9h.01"/>';

  @override
  Widget build(BuildContext context) {
    final color =
        DefaultTextStyle.of(context).style.color ??
        Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.string(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
          'fill="none" stroke="currentColor" stroke-width="1.8" '
          'stroke-linecap="round" stroke-linejoin="round">$svg</svg>',
          theme: SvgTheme(currentColor: color),
          width: size,
          height: size,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(label, style: style)),
      ],
    );
  }
}
