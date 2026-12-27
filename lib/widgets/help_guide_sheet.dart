import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/theme/theme_provider.dart';

class HelpGuideSheet extends StatelessWidget {
  final String role;
  const HelpGuideSheet({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final sections = _sectionsFor(role);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('📖 كيف أستخدم التطبيق',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: c.text)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Text('اضغط على أي قسم لقراءة الشرح.',
                  style: TextStyle(color: c.muted, fontSize: 13)),
              const SizedBox(height: 8),
              ...sections.map(
                (s) => Card(
                  child: ExpansionTile(
                    title: Text(s.$1,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: c.text)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: s.$2
                            .map((line) => Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 3),
                                  child: Text('• $line',
                                      style: TextStyle(
                                          color: c.text, height: 1.5)),
                                ))
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<(String, List<String>)> _sectionsFor(String r) {
    const common = [
      (
        '🔑 الدخول والتنقل',
        [
          'أدخل الكود الذي استلمته من الإدارة.',
          'الطالب والمصحح يكتبان الاسم في الخانة الثانية، والإدارة تكتب كلمة السر.',
          'اضغط دخول، وتبقى مسجلاً حتى تضغط تسجيل الخروج.',
          'تنقّل بين الأقسام من الشريط السفلي.',
        ]
      ),
      (
        '💬 الدردشة والتبليغات',
        [
          'غرفة 📢 التبليغات هي الأولى، وفيها إعلانات الإدارة وهي للقراءة فقط.',
          '💬 المصحح: محادثة خاصة بين الطالب ومصححه.',
          'مجموعة: للقراءة فقط للطلاب، ويكتب فيها المصحح والمساعد والمدير.',
          'اضغط على أي رسالة للتفاعل معها (👍 ❤️ 😂 😡 😮 😢) أو تعديلها أو رؤية سجل التعديلات. الحذف للمدرس والمصحح فقط.',
          'زر 📷 لإرسال صورة.',
        ]
      ),
      (
        '🎨 تغيير الألوان',
        [
          'وضع الشاشة: تلقائي (حسب هاتفك) أو فاتح أو داكن.',
          'لون الثيم: يغيّر لون الأزرار والعناوين والشريط السفلي.',
          'لون الحبر: لون القلم عند الكتابة على الورقة.',
          'دمج الألوان: اختر لونين، وحرّك المنزلق لتحديد نسبة كل لون، ثم اضغط تطبيق.',
        ]
      ),
    ];

    const stu = [
      (
        '🔗 ربط حسابك بتليكرام',
        [
          'إن ظهر في أعلى «امتحاناتي» صندوق اربط حسابك بتليكرام، اضغط فتح في تطبيق تليكرام ثم Start.',
          'الربط اختياري: يفيدك لتصلك التذكيرات والدرجة على تليكرام. تسليم الإجابات يتم من داخل المنصة.',
        ]
      ),
      (
        '📝 الامتحانات وحالاتها',
        [
          'قسم امتحاناتي يعرض الامتحانات: المفتوحة أولاً ثم القادمة ثم المنتهية.',
          'قادم: لم يبدأ بعد، ويظهر داخله عدّاد تنازلي للبداية.',
          'مفتوح الآن: الامتحان جارٍ، ويظهر الوقت المتبقي بالعدّاد.',
          'منتهي: انتهى الوقت وانتهى التسليم.',
        ]
      ),
      (
        '📤 كيف أسلّم إجابتي',
        [
          'افتح الامتحان وقت بدئه واقرأ الأسئلة.',
          'اكتب إجابتك على الورق ثم صوّر كل صفحة.',
          'اضغط + إضافة صور واختر صور صفحاتك (تُضغط وتُرفع تلقائياً).',
          'يمكنك استبدال أي صورة مرفوعة حتى نهاية وقت الامتحان، ثم اضغط إنهاء التسليم.',
        ]
      ),
      (
        '✅ بعد التصحيح',
        [
          'تظهر أوراقك بعد التصحيح مع ملاحظات المصحح المكتوبة عليها.',
          'تظهر النتيجة الكلية ودرجة كل سؤال، وبعد انتهاء الامتحان تظهر الإجابة النموذجية.',
          'اضغط على أي صفحة لعرضها بملء الشاشة مع التكبير والتدوير.',
        ]
      ),
      (
        '🙋 طلب مراجعة الدرجة',
        [
          'افتح الامتحان بعد التصحيح واضغط طلب مراجعة الدرجة أسفل النتيجة.',
          'طلب واحد في كل مرة وبحد أقصى 3 طلبات لكل امتحان.',
        ]
      ),
    ];

    const gr = [
      (
        '📋 قائمة الأوراق',
        [
          'في التصحيح اختر الامتحان فتظهر أوراق الطلاب مع الفلاتر والبحث بالاسم أو الكود.',
        ]
      ),
      (
        '✏️ التصحيح على الورقة',
        [
          '✋ تمرير: للتنقل بين الصفحات وتكبيرها دون رسم.',
          '✏️ قلم: للكتابة والعلامات على الورقة. 🧽 ممحاة: لمسح الرسم. ↩ تراجع: يلغي آخر رسم.',
          'اضغط زر التكبير لعرض الورقة بملء الشاشة مع الرسم والتدوير.',
        ]
      ),
      (
        '💬 العبارات الجاهزة والإملاء',
        [
          'تحت خانة ملاحظة للطالب عبارات جاهزة، ويمكنك حفظ حتى 12 عبارة خاصة.',
          'زر 🎤 إملاء صوتي يحوّل كلامك إلى نص داخل الملاحظة.',
        ]
      ),
      (
        '📩 طلبات المراجعة والدرجات',
        [
          'عدّل الدرجة واحفظها إن لزم، ثم اكتب ردك واضغط إرسال الرد وإغلاق الطلب.',
        ]
      ),
    ];

    const as = [
      (
        '👀 المتابعة',
        [
          'قسم المتابعة يعرض الامتحانات وحالة تسليم كل طالب للمشاهدة دون تعديل الدرجات.',
        ]
      ),
      (
        '📈 الإحصائيات والتصدير',
        [
          'اضغط 📈 الإحصائيات لعرض المتوسط وتوزيع الطلاب وتصدير النتائج PDF.',
        ]
      ),
    ];

    const ad = [
      (
        '👥 إدارة الطلاب والمجموعات والفريق',
        [
          'أضف طلاباً فردياً أو جماعياً (سطر لكل طالب)، أو ابحث عن طالب مسجّل مسبقاً لإضافته لمجموعة.',
          'أنشئ مجموعات وحدد لها مدرساً ومصححين ومساعدين وصلاحيات التكليف.',
        ]
      ),
      (
        '📝 إدارة الامتحانات والإحصائيات',
        [
          'أنشئ امتحاناً، ارفع صور الأسئلة والإجابة النموذجية، وتابع التصحيح وصدّر النتائج PDF.',
        ]
      ),
    ];

    if (r == 'student') return [...stu, ...common];
    if (r == 'grader') return [...gr, ...common];
    if (r == 'assistant') return [...as, ...common];
    return [...ad, ...common];
  }
}
