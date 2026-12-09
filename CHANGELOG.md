# سجل التغييرات

## 2026-12-09 (فحص أنواع الخادم)

- إضافة `backend_addon/tsconfig.json` وسكربت `npm run typecheck` (يفحص `_worker.js` المبني) وخطوة في CI.
- إضافة typedef `Doc` وأنواع صريحة لـ `toDoc` و`fget` و`fq` و`decF`: انخفضت أخطاء الأنواع من 131 إلى 0.
- تحديد أنواع مصفوفات محلية (`cand` و`todo` و`parts` و`userParts` و`by` و`user`) بـ JSDoc دون تغيير السلوك.
- ملاحظة: `// @ts-check` داخل ملفات `src/*.part.js` لا يعمل فرادى لأنها أجزاء من دالة واحدة؛ الفحص الفعلي على `_worker.js` المبني.

## 2026-12-09 (مراجعة الجودة)

- حذف نسخ ملفات السجلات المكررة من الجذر (النسخ الأصلية باقية في `docs/logs/`).
- حذف مجلدات `linux/` و`macos/` و`windows/` (التطبيق موجّه للموبايل والويب).
- حذف `MainActivity.kt` المكرر ذي الحزمة غير المطابقة لمساره.
- استخراج `MatchmakingRadarDialog` من `online_quizzes_screen.dart` إلى `screens/quiz/widgets/`.
- إعادة تسمية `_ColorPickerBox` إلى `_buildColorPickerBox` (تنبيه lowerCamelCase).
- استبدال `Color.red` المهجورة في الاختبارات.
- استبدال `widget_test.dart` باختبارات widget حقيقية (StatusTag وScoreRing وexamStatusTag).
- لم يُشغَّل `flutter analyze` ولا `flutter test` لغياب Flutter SDK في بيئة العمل؛ شغّلهما محلياً.

## 2026-12-09

- تحديث قيد `intl` إلى `^0.20.3` ليتوافق مع `flutter_localizations` في Flutter 3.50.
- إصلاح نص عربي متعدد الأسطر في شاشة «اختبر نفسك» كان يمنع الترجمة.
- استبدال اختبار Flutter الافتراضي الذي كان يشير إلى `MyApp` غير موجود باختبار RTL عربي قابل للتشغيل.
- توسيع اختبار الخادم ليشغّل كل ملفات `tests/*.test.mjs`.
- إضافة أمر `npm run check` لفحص صياغة Worker.
- تحديث CI ليشغّل اختبارات الخادم وفحص الصياغة وتحليل Flutter وتغطية الاختبارات.
- إضافة حد 4,000,000 بايت لطلبات JSON في مسارات الدخول والـ API.
- إضافة `FINAL_REPORT.md` بالمخرجات الفعلية ونطاق التنفيذ والقيود والتقييم الذاتي.
- تقسيم أربعة مكونات بصرية إلى ملفات مستقلة مع الحفاظ على عقود الواجهات.
- نجاح بناء Web release؛ تعذر APK بسبب غياب Android SDK.
- توثيق حالة GitHub وسبب تعذر نشر Cloudflare لرفض التوكن.
