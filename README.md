# منصة امتحاناني — النسخة النهائية (Flutter SDK)

تطبيق **امتحاناني** الكامل على **Flutter SDK**، متوافق مع خادم `_worker.js`، ويشمل جميع خصائص المنصة الأصلية بالإضافة إلى:
- **المساعد الذكي للطلاب** (`/api/ai/ask`)
- **الامتحانات الأونلاين والنقاط ولوحة الفائزين** (`/api/quizzes`, `/api/quiz`, `/api/quiz/submit`, `/api/quiz/leaderboard`)
- **تحدي صديق بالايدي الخاص** (`/api/challenge/find`, `/api/challenge/create`, `/api/challenges`, `/api/challenge/submit`)

## 1. إعداد رابط الخادم
عدّل `baseUrl` في `lib/core/config/app_config.dart` إلى رابط النطاق الخاص بك بصيغة `HTTPS` (مطلوب لحفظ كوكي الجلسة `__Host-session`):

```dart
static const String baseUrl = String.fromEnvironment(
  'BASE_URL',
  defaultValue: 'https://your-exam-domain.com',
);
```

## 2. الخادم (`_worker.js`)
`backend_addon/_worker.js` **ملف مُولَّد** من الملفات الصغيرة في `backend_addon/src/` (مسارات مقسّمة حسب المجال). لا تعدّله يدوياً:
```bash
cd backend_addon
npm run build   # يولّد _worker.js
npm test        # يتحقق أن _worker.js مطابق لـ src/ ثم يشغّل الاختبارات
```
ارفع `_worker.js` الناتج إلى Cloudflare، وأضف متغير البيئة `GEMINI_API_KEY` لتفعيل المساعد الذكي. تفاصيل الملفات في `backend_addon/src/README.md`.

## 3. التشغيل والبناء والرفع للمتاجر
```bash
flutter create . --project-name imtihanani --org com.imtihanani.app
flutter pub get
flutter test

# بناء حزمة Google Play (AAB) أو APK
flutter build appbundle --release --dart-define=BASE_URL=https://your-exam-domain.com
flutter build apk --release --dart-define=BASE_URL=https://your-exam-domain.com

# بناء نسخة iOS (على macOS)
flutter build ipa --release --dart-define=BASE_URL=https://your-exam-domain.com
```

> ملفات الأذونات (`android/app/src/main/AndroidManifest.xml` و`ios/Runner/Info.plist`) مهيأة مسبقاً للكاميرا والمعرض والميكروفون وروابط تليكرام.

## 4. ما تغيّر في هذه النسخة (إصلاحات الأمان والاستقرار)
- **المسابقات الأونلاين:** الخادم لا يرسل الإجابات الصحيحة للطلاب ولا الأسئلة قبل موعد البدء، ويحسب الدرجة بنفسه، ويتحقق من نافذة الوقت، ويسمح بمحاولة واحدة فقط (إنشاء ذري عبر `fcreate`). المراجعة والشرح تصل بعد التسليم.
- **التحديات:** التحقق من أن المستخدم طرف في التحدي، منع تحدي النفس وإعادة التسليم، كتابة حقول كل طرف على حدة، وقفل لمنع مطابقة عشوائية مزدوجة.
- **بنك الأسئلة:** `/api/bank` لا يعيد `ans` و`modelAnswer` للطلاب، والتصحيح عبر `/api/bank/check` (اختيار من متعدد، كتابي، أو `giveUp`).
- **مفتاح Gemini** يُرسل في ترويسة `x-goog-api-key` بدل الرابط.
- **تسجيل الأخطاء:** `AppLog` و`RemoteErrorReporter` للسجلات السريعة، مع Sentry native crash reporting عند تمرير `--dart-define=SENTRY_DSN=...` في الإصدار.
- **`ApiClient`:** إصلاح سباق التهيئة (`late final dio`) وتحويل أخطاء Dio إلى رسائل مفهومة.
- **إصلاح أخطاء ترجمة:** `\${...}` و`w.\$2` في ملفات Dart، وملف الاختبارات.
- `android:allowBackup="false"`.

> **مهم عند النشر:** استبدل ملف `_worker.js` في Cloudflare بالنسخة المرفقة (تحتوي التعديلات)، وأعد نشر التطبيق معاً. التطبيق الجديد يعتمد على أن الخادم لا يرسل `ans`.

## 5. الاختبارات وCI
```bash
# الخادم (يشغّل كود المسارات الحقيقي من _worker.js مع قاعدة بيانات وهمية) — 10 اختبارات
cd backend_addon && npm test

# التطبيق
flutter test

# فحوصات CI المحلية
dart format --output=none --set-exit-if-changed .
flutter analyze --no-fatal-infos
flutter test --coverage
flutter build apk --debug
```
يشغّل `.github/workflows/ci.yml` اختبارات الخادم وفحص مطابقة `_worker.js` لـ `src/` وفحص الأنواع (`npm run typecheck`) وتحليل Flutter واختباراته مع التغطية (`flutter test --coverage`) تلقائياً عند كل push (دون فرض حد تغطية آلي في CI حالياً). يتطلب بناء `release` وجود `android/key.properties` ومفتاح رفع صحيح؛ لا يوجد مسار لتوقيع release بمفتاح debug.

في تحقق المرحلة الثانية استُخدم Flutter 3.29.3 وDart 3.7.2؛ نجح `flutter pub get` و`dart format --output=none --set-exit-if-changed .` و`flutter analyze` بدون ملاحظات، ونجح اختبار الوحدة الأساسي `14/14`. يلزم توفر Android SDK لتشغيل `flutter build apk --debug`. إذا انهار `frontend_server` عند اختبارات Widget الكبيرة، أعد التشغيل في بيئة Flutter كاملة بعد تنظيف `.dart_tool` و`build`، ولا تعتبر النتيجة تغطية نهائية قبل نجاح `flutter test --coverage`.

## 6. البنية البرمجية (Architecture)
```
Screen / Provider  →  Repository  →  ApiGateway (ApiClient)  →  الخادم
```
- **الشاشات لا تعرف روابط الخادم**: كل استدعاء شبكة يمر عبر `lib/repositories/` (auth, chat, user, group, exam, grading, quiz, ai, prefs, media).
- **`ApiGateway`** واجهة مجردة؛ `ApiClient` ينفّذها. في الاختبارات استخدم نسخة وهمية: `ExamRepository(FakeGateway())` (انظر `test/repositories_test.dart`).
- أي نقطة نهاية جديدة تُضاف **في المستودع المناسب فقط**، لا في الشاشة.
- **التنقل:** كل فتح شاشة يمر عبر `AppNav.push` (`lib/core/navigation/app_nav.dart`).
- **التعريب:** التطبيق عربي حالياً، والمصدر الموحد للنصوص هو `AppStrings`. لا توجد ملفات توليد `AppLocalizations` أو ARB حالياً، ولا تُستخدم `AppLocalizations` في الواجهات؛ عند إضافة لغة ثانية يجب تنفيذ هجرة صريحة قبل إعادة تفعيل التوليد.
- **منطق الحالة خارج الواجهة:** مثال `StudentExamsProvider` (التحميل والترتيب) مع اختبارات في `test/student_exams_provider_test.dart`.
- **ودجات مستخرجة:** `lib/screens/student/widgets/` (بطاقة الامتحان، ورقة الأسئلة، شريط الرفع، بطاقة الاعتراض).

## 7. نشر Cloudflare Pages Worker

يُبنى الخادم من أجزاء `backend_addon/src/` ولا يُعدّل `backend_addon/_worker.js` يدويًا:

```bash
cd backend_addon
npm ci
npm run build
npm test
wrangler pages deploy . --project-name chem-exam
```

أضف أسرار Pages من الطرفية. كل أمر يفتح إدخالًا مخفيًا للقيمة؛ لا تضع القيم في Git أو في المحادثة:

```bash
wrangler pages secret put FIREBASE_KEY --project-name chem-exam
wrangler pages secret put SESSION_SECRET --project-name chem-exam
wrangler pages secret put OWNER_PASS --project-name chem-exam
wrangler pages secret put ADMIN_PASS --project-name chem-exam
wrangler pages secret put ASSIST_PASS --project-name chem-exam
wrangler pages secret put BOT_TOKEN --project-name chem-exam
wrangler pages secret put WEBHOOK_SECRET --project-name chem-exam
wrangler pages secret put BOT_USERNAME --project-name chem-exam
wrangler pages secret put GEMINI_API_KEY --project-name chem-exam
wrangler pages secret put GOOGLE_SERVER_CLIENT_ID --project-name chem-exam   # مطلوب: معرّف عميل Google (Web). عدة معرّفات مفصولة بفواصل. بدونه يُرفض تسجيل Google
```

بعد النشر افحص:

```bash
curl --fail https://chem-exam.pages.dev/api/health
```

## 8. Firestore و FCM في مشروع chem-exam-288a9

`firebase.json` و`.firebaserc` و`firestore.rules` و`firestore.indexes.json` جاهزة (المشروع الفعلي هو `chem-exam-288a9` كما في `.firebaserc`). القواعد تمنع كل وصول مباشر من تطبيقات العملاء، والخادم فقط يستخدم حساب الخدمة عبر `FIREBASE_KEY`.

```bash
firebase login
firebase use chem-exam-288a9
firebase deploy --only firestore:rules,firestore:indexes
```

### صلاحيات حساب الخدمة (Service Account) و FCM
1. في **Google Cloud Console** لمشروع `chem-exam-288a9`، فعّل **Firebase Cloud Messaging API**.
2. أنشئ حساب خدمة بصلاحيتي:
   - `Cloud Datastore User` (للوصول إلى Firestore)
   - `Firebase Cloud Messaging API Admin` (لإرسال إشعارات FCM HTTP v1)
3. ضع ملف JSON في `FIREBASE_KEY` عبر Pages Secret ولا ترفعه إلى المستودع. لتدوير المفتاح: أنشئ مفتاحًا جديدًا، حدّث السر، افحص `/api/health` (تحقّق أن `fcm: "ok"`), ثم احذف المفتاح القديم.

### إشعارات iOS (APNs و GoogleService-Info.plist)
- من **Apple Developer Portal → Keys** أنشئ مفتاح **APNs (`.p8`)** وارفعه في **Firebase Console → Project Settings → Cloud Messaging → Apple app configuration** مع `Key ID` و`Team ID`.
- أضف تطبيق iOS في Firebase بحزمة `com.imtihanani.app` وحمّل `GoogleService-Info.plist` وضعه في `ios/Runner/GoogleService-Info.plist` (أو كسر `GOOGLE_SERVICE_INFO_PLIST_BASE64` في GitHub Actions). ملفا `ios/Runner/Runner.entitlements` و`UIBackgroundModes` (`remote-notification`) مهيّآن مسبقاً.

### بصمة التوقيع (SHA-1 / SHA-256) وتقييد مفتاح API
- سجّل بصمات **SHA-1** و**SHA-256** (لكل من مفتاح الرفع upload key ومفتاح Google Play App Signing) في **Firebase Console → Project Settings → Your apps (`com.imtihanani.app`)** ثم أعد تنزيل `google-services.json` لكي يعمل تسجيل Google على Android دون الخطأ `10`.
- قيّد مفتاح `API key` الموجود في `google-services.json` من **Google Cloud Console → APIs & Services → Credentials** بحزمة التطبيق `com.imtihanani.app` وبصمة SHA-1.

سياسة الاحتفاظ المقترحة للتسليمات هي 60 يومًا. عند اعتمادها، أضف حقل Firestore باسم `expireAt` من نوع Timestamp إلى كل تسليم جديد، فعّل TTL لهذا الحقل، وتأكد من حذف ملفات الصفحات المقابلة من R2 أو `pgi` قبل حذف وثيقة التسليم. لا يُفعّل TTL وحده قبل إضافة تنظيف الملفات التابعة حتى لا تبقى بيانات يتيمة.

## 9. أسرار GitHub Actions

أضف هذه القيم في Settings → Secrets and variables → Actions:

- `BASE_URL`
- `GOOGLE_SERVER_CLIENT_ID`
- `GOOGLE_SERVICES_JSON_BASE64` *(اختياري — يُكتب كـ `android/app/google-services.json` وقت البناء؛ البناء بدونه ينجح لكن دون إشعارات FCM)*
- `CLOUDFLARE_API_TOKEN`
- `CLOUDFLARE_ACCOUNT_ID`
- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

لا تُنشئ ملف `key.properties` أو ترفع keystore إلى Git. workflow البناء ينشئهما مؤقتًا ثم ينتهي بهما داخل بيئة GitHub Actions.

## 10. مراقبة الأعطال عبر Cloudflare Workers Logs (`client-error`)

يرسل التطبيق في وضع الإصدار (Release) تقارير الأعطال غير الشخصية عبر `RemoteErrorReporter` إلى `POST /api/client-log` مرفقةً برقم النسخة (`APP_VERSION` الممرّر عبر `--dart-define=APP_VERSION=${{ github.ref_name }}` في workflow الإصدار).

لـمراقبة الأعطال على Cloudflare:
1. افتح **Cloudflare Dashboard → Workers & Pages → `chem-exam` → Logs** (أو Real-time Logs) وتأكد من تفعيل **Workers Logs** في الإعدادات (`Observability`).
2. فلتر السجلات بالكلمة المفتاحية `client-error` أو عبر الطرفية:
   ```bash
   wrangler pages deployment tail --project-name chem-exam --format pretty | grep "client-error"
   ```
3. يظهر في كل سطر: `where` (موضع العطل)، `platform`، `version` (نسخة التطبيق)، ونص الخطأ ومقتطف المكدس دون أي بيانات شخصية.

### سجلات الخادم (Gemini والحد)

بالإضافة إلى `client-error` يكتب الخادم سطرين منظّمين قابلين للتصفية في Workers Logs:

- `gemini-error {"m":"<النموذج>","st":<رمز الحالة>,"e":"<نص الخطأ مقتطع>"}` عند فشل أي استدعاء لـ Gemini (نص أو صور). `st` = 0 يعني استثناء شبكة/مهلة، و`st` = 200 مع `e` فارغ يعني رد فارغ (غالبًا حجب أمان).
- `ai-rate-limited {"r":"student","wait":<دقائق>}` عند بلوغ حد سؤال/ساعة.

اقتراح تنبيه (من لوحة Cloudflare → Notifications): نبّه عند ارتفاع أسطر `gemini-error` بحالة 404 (نموذج أُوقف) أو 429/5xx بكثرة. ظهور `404` متكررًا غالبًا يعني أن نموذجًا في القائمة تم إيقافه فيُغيَّر عبر `GEMINI_MODEL` أو `GEMINI_IMAGE_MODEL` دون نشر جديد.

## 11. قائمة أصول متجر Google Play (للرفع اليدوي)

قبل رفع ملف `app-release.aab` على Google Play Console، جهّز الأصول التالية:
- **أيقونة التطبيق:** `512×512` بكسل (PNG شفاف/كامل، حتى 1 ميجابايت).
- **الصورة المميزة (Feature Graphic):** `1024×500` بكسل (PNG/JPEG).
- **لقطات الشاشة (Screenshots):** 2–8 لقطات من محاكي أو جهاز حقيقي (16:9 أو 9:16، شاشة تسجيل الدخول، الامتحانات، الملازم س&ج، المسابقات، المساعد الذكي).
- **الوصف القصير (≤ 80 حرف):**
  > منصة امتحاناني للسادس إعدادي: امتحانات، ملازم س&ج، تحديات، ومساعد ذكي.
- **الوصف الطويل:**
  > تطبيق امتحاناني المخصص لطلبة السادس الإعدادي في العراق: أدِّ امتحاناتك الإلكترونية، ارفع أوراق الإجابة بسهولة، راجع الملازم بصيغة سؤال وجواب، نافس زملاءك في مسابقات وتحديات المحافظات، واستفد من المساعد الذكي المخصص للمنهج العراقي.
- **رابط سياسة الخصوصية:** انشر `PRIVACY_POLICY.md` على صفحة ويب عامة (مثل `https://chem-exam.pages.dev/privacy`) وأضف الرابط في Google Play Console.
