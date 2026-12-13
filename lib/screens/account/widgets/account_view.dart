import 'package:flutter/material.dart';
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

    final graded = controller.exams
        .where((e) => controller.mine[e.id]?.graded == true)
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (!isStudent)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('الدور: ${AppConstants.roleLabel(user.role)}',
                      style: TextStyle(color: c.muted)),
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
                      child: const Text('تسجيل الخروج')),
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
                        radius: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.name,
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text('الاسم والبروفايل الشخصي',
                                style: TextStyle(fontSize: 12, color: c.muted)),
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
                  _infoRow(AppStrings.group, user.gname, c),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('تليكرام', style: TextStyle(color: c.muted)),
                        StatusTag(user.tg ? 'مربوط' : 'غير مربوط',
                            tone: user.tg ? TagTone.green : TagTone.red),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: user.isSubscriptionActive ? c.okBg : c.noBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          user.isSubscriptionActive
                              ? Icons.verified_rounded
                              : Icons.lock_clock_rounded,
                          color: user.isSubscriptionActive ? c.ok : c.no,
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
                                  color:
                                      user.isSubscriptionActive ? c.ok : c.no,
                                ),
                              ),
                              if (user.subRemainingMs > 0)
                                Text(
                                  user.subRemainingMs >= 86400000
                                      ? 'متبقي ${(user.subRemainingMs / 86400000).ceil()} يوم'
                                      : 'متبقي ${(user.subRemainingMs / 3600000).floor()} س و ${((user.subRemainingMs % 3600000) / 60000).floor()} د',
                                  style:
                                      TextStyle(fontSize: 12, color: c.muted),
                                ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await AppNav.push(context,
                                const SubscriptionLockScreen(embedded: false));
                            if (context.mounted) {
                              controller.loadStudentAccount(context: context);
                            }
                          },
                          child: Text(user.isSubscriptionActive
                              ? 'تجديد'
                              : 'تفعيل الآن'),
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
                              child: const Text('تسجيل الخروج'))),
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
                  Builder(builder: (_) {
                    final avgPct = graded.isEmpty
                        ? 0
                        : (graded.fold<double>(0, (acc, e) {
                                  final mx = e.maxScore > 0 ? e.maxScore : 1;
                                  return acc +
                                      (controller.mine[e.id]!.total / mx * 100);
                                }) /
                                graded.length)
                            .round();
                    return Text(
                      'سجل الدرجات${graded.isNotEmpty ? " · المعدل $avgPct%" : ""}',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700),
                    );
                  }),
                  const SizedBox(height: 8),
                  if (graded.isEmpty)
                    Text('لا توجد درجات بعد', style: TextStyle(color: c.muted))
                  else
                    ...graded.map((e) {
                      final s = controller.mine[e.id]!;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(e.title),
                        subtitle: Text(Formatters.formatDateTime(e.start),
                            style: TextStyle(color: c.muted, fontSize: 12)),
                        trailing: StatusTag(
                          '${Formatters.formatNum(s.total)} / ${Formatters.formatNum(e.maxScore)}',
                          tone: TagTone.green,
                        ),
                        onTap: () => AppNav.push(
                            context, StudentExamDetailScreen(exam: e)),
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
              title: const Text('تنظيف المنصة',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                Text(
                  'يحذف جميع الامتحانات وتسليمات الطلاب وصورهم وجميع حسابات الطلاب نهائياً. حسابات الإدارة والمصحّحين والمساعدين والمجموعات والأخبار تبقى. لا يمكن التراجع.',
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                TextField(
                    controller: controller.wipeCodeCtrl,
                    decoration: const InputDecoration(labelText: 'كود المدير')),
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
                const Text('⚙️ المساعدة والمظهر',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => HelpGuideSheet(role: user.role),
                      ),
                      child: const Text('📖 كيف أستخدم التطبيق'),
                    ),
                    OutlinedButton(
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const ThemeMixerSheet(),
                      ),
                      child: const Text('🎨 الألوان'),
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
            Text(v.isEmpty ? '—' : v,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
