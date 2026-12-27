import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/theme_provider.dart';

enum LegalDocType { terms, privacy }

class LegalDocsSheet extends StatelessWidget {
  final LegalDocType type;
  final VoidCallback? onAccept;

  const LegalDocsSheet({
    super.key,
    required this.type,
    this.onAccept,
  });

  static Future<void> show(
    BuildContext context,
    LegalDocType type, {
    VoidCallback? onAccept,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LegalDocsSheet(type: type, onAccept: onAccept),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final isTerms = type == LegalDocType.terms;
    final title = isTerms
        ? 'شروط الاستخدام — منصة امتحاناتي'
        : 'سياسة الخصوصية — منصة امتحاناتي';
    final subtitle = isTerms
        ? 'آخر تحديث: ديسمبر 2026 • يرجى قراءة الشروط بعناية قبل استخدام المنصة'
        : 'آخر تحديث: ديسمبر 2026 • التزامنا بحماية بياناتك وفق معايير Google Play';

    final sections = isTerms ? _termsSections : _privacySections;

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (ctx, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: c.border.withValues(alpha: 0.6)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: c.muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isTerms
                          ? Icons.gavel_rounded
                          : Icons.privacy_tip_outlined,
                      color: c.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: c.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: c.muted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(Icons.close_rounded, color: c.muted),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: c.border.withValues(alpha: 0.5)),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                itemCount: sections.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final sec = sections[i];
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sec.heading,
                          style: TextStyle(
                            color: c.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...sec.points.map(
                          (pt) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '• ',
                                  style: TextStyle(
                                    color: c.primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    pt,
                                    style: TextStyle(
                                      color: c.text,
                                      fontSize: 13,
                                      height: 1.55,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(
                  top: BorderSide(color: c.border.withValues(alpha: 0.5)),
                ),
              ),
              child: Row(
                children: [
                  if (onAccept != null) ...[
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          onAccept!.call();
                          Navigator.of(ctx).pop();
                        },
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('قرأت وأوافق'),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 46),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                      child: const Text('إغلاق'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalSection {
  final String heading;
  final List<String> points;
  const _LegalSection(this.heading, this.points);
}

const List<_LegalSection> _termsSections = [
  _LegalSection('1. القبول ونطاق الخدمة', [
    'بتسجيلك الدخول أو إنشاء حساب في تطبيق «امتحاناتي»، فإنك توافق على الالتزام بشروط الاستخدام هذه وسياسة الخصوصية.',
    'المنصة مخصصة للأغراض التعليمية لطلبة السادس الإعدادي في العراق والكادر التعليمي المعتمد.',
  ]),
  _LegalSection('2. حساب الطالب والتجربة المجانية', [
    'يرتبط كل حساب طالب ببريد Google واحد فقط، ويُمنح الحساب الجديد فترة تجربة مجانية لمدة 3 ساعات للاستخدام التقييمي.',
    'يُحظر إنشاء حسابات متعددة أو حذف الحساب وإعادة التسجيل بغرض تكرار التجربة المجانية أو التحايل على نظام النقاط والتحديات.',
    'المستخدم مسؤول عن الحفاظ على سرية حسابه وعدم مشاركته أو بيعه لطرف ثالث.',
  ]),
  _LegalSection('3. الاستخدام العادل والسلوك المقبول', [
    'يُمنع استخدام أي أدوات آلية أو برمجيات خارجية أو محاولة استغلال ثغرات المنصة أو التلاعب بنتائج المسابقات والامتحانات.',
    'يلتزم الطالب برفع صور إجابات وأسئلة تعليمية فقط، ويُمنع إرسال أي محتوى مسيء أو مخالف للآداب أو خارج الإطار الدراسي في غرف الدراسة أو المساعد الذكي.',
  ]),
  _LegalSection('4. الملكية الفكرية والمحتوى', [
    'جميع بنوك الأسئلة، الشروحات، الملازم، والتصاميم داخل التطبيق مملوكة لمنصة امتحاناتي ولا يجوز نسخها أو إعادة نشرها أو بيعها دون إذن خطي مسبق.',
  ]),
  _LegalSection('5. المساعد الذكي والتصحيح', [
    'المساعد الذكي (Gemini) وسيلة مساعدة للمراجعة والتصحيح الأولي وتنظيم الجدول، ولا يُعد بديلاً عن التقييم الرسمي أو المدرس.',
  ]),
  _LegalSection('6. تعليق الحساب وحذفه', [
    'تحتفظ الإدارة بحق تقييد أو إيقاف أي حساب يثبت مخالفته لهذه الشروط دون إشعار مسبق.',
    'يحق للطالب حذف حسابه وبياناته نهائياً في أي وقت من داخل التطبيق عبر: حسابي ← حذف الحساب.',
    'للاستفسارات والدعم: تيليجرام الإدارة @${AppConstants.adminTelegramHandle}.',
  ]),
];

const List<_LegalSection> _privacySections = [
  _LegalSection('1. البيانات التي نجمعها', [
    'الاسم الكامل وعنوان البريد الإلكتروني (Google Sign-In): يُستخدم لإنشاء حساب الطالب والتحقق من الهوية وإدارة فترة التجربة والاشتراك.',
    'صور أوراق الإجابات والأسئلة: يرفعها الطالب طوعاً لتسليم الامتحانات أو لاستخدام المساعد الذكي.',
    'معرّف الإشعارات (FCM Push Token): يُستخدم حصراً لإرسال تنبيهات الامتحانات والنتائج والدردشة والتحديات.',
    'المحافظة ونتائج المسابقات: لتحديد الترتيب في لوحة المتصدرين والمطابقة في التحديات.',
    'تقارير الأعطال غير الشخصية: تُرسل عند حدوث عطل تقني في وضع الإصدار دون بيانات شخصية للمساعدة في استقرار التطبيق.',
  ]),
  _LegalSection('2. استخدام البيانات ومشاركتها', [
    'لا نبيع أو نؤجر بيانات المستخدمين لأي جهة خارجية ولا نعرض إعلانات مخصصة.',
    'تُرسل الصور أو النصوص المقدَّمة إلى المساعد الذكي إلى واجهة Gemini API للمعالجة التعليمية فقط.',
    'تُحفظ البيانات في خوادم مؤمنة (Cloudflare Workers وGoogle Cloud Firestore وR2) مع تشفير النقل عبر HTTPS.',
  ]),
  _LegalSection('3. الاحتفاظ بالبيانات وحذف الحساب', [
    'يُحتفظ ببيانات الحساب طوال فترة استخدام الطالب للتطبيق، ويُحذف رمز الإشعارات (FCM Token) فوراً عند تسجيل الخروج أو حذف الحساب أو انتهاء صلاحيته.',
    'حق الحذف الفوري: يمكن للطالب حذف حسابه وبياناته (التسليمات وصورها، الرسائل، الاعتراضات، نتائج المسابقات، وطلبات الاشتراك والصداقة) نهائياً من داخل التطبيق عبر: حسابي ← حذف الحساب.',
    'ما يُحتفظ به بعد الحذف: يُحتفظ فقط بتجزئة تشفيرية غير قابلة للعكس (SHA-256) لمعرّف Google مع حالة التجربة والاشتراك لمنع تكرار التجربة المجانية أو استغلال الحذف.',
  ]),
  _LegalSection('4. التواصل', [
    'للاستفسارات أو طلبات الخصوصية وحذف البيانات: تيليجرام الإدارة @${AppConstants.adminTelegramHandle}.',
  ]),
];
