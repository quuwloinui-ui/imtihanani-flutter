# دليل تسليم ونشر تطبيق «امتحاناني» على Google Play (`com.imtihanani.app` — `21.0.8+46`)

هذا الدليل مخصّص لصاحب حساب Google Play Console لإكمال النشر بالترتيب دون نواقص.

---

## 1. ملفات التوقيع والأسرار (موجودة في مجلد `signing/`)
> **تنبيه أمني:** لا ترفع محتويات مجلد `signing/` (`release.keystore` و`key.properties`) إلى مستودع Git أبداً.

* **بيانات المفتاح (`release.keystore` — نوع PKCS12):**
  * `storePassword`: `5f7e789027e6702b54177ce4`
  * `keyPassword`: `5f7e789027e6702b54177ce4`
  * `keyAlias`: `imtihani`
* **أسرار GitHub Actions (Settings → Secrets and variables → Actions):**
  * `ANDROID_KEYSTORE_BASE64`: محتوى `signing/KEYSTORE_BASE64.txt`
  * `ANDROID_KEYSTORE_PASSWORD`: `5f7e789027e6702b54177ce4`
  * `ANDROID_KEY_PASSWORD`: `5f7e789027e6702b54177ce4`
  * `ANDROID_KEY_ALIAS`: `imtihani`
  * `BASE_URL`: `https://chem-exam.pages.dev`
  * `GOOGLE_SERVER_CLIENT_ID`: `443004357905-otn3cnm0t16mjhsepuarlk6er59huurc.apps.googleusercontent.com`
  * `GOOGLE_SERVICES_JSON_BASE64`: قيمة Base64 لملف `android/app/google-services.json` المحدّث المرفق في المشروع.
  * `SENTRY_DSN`: رابط مشروع Sentry (إن وُجد).

> **تحديث خادم Cloudflare:** تأكد أن متغير `GOOGLE_SERVER_CLIENT_ID` في لوحة Cloudflare لمشروع `chem-exam` يحتوي على `443004357905-otn3cnm0t16mjhsepuarlk6er59huurc.apps.googleusercontent.com` (يدعم الخادم وضع أكثر من معرّف مفصولة بفاصلة `,`).

---

## 2. نشر سياسة الخصوصية (HTTPS)
* الملف جاهز في `web/privacy-policy.html` (ومصدره `PRIVACY_POLICY.md`) ويتضمن البريد الرسمي `zelam865r@gmail.com` وطريقة حذف الحساب من داخل التطبيق (`حسابي ← حذف الحساب`) ومن خارجه عبر البريد.
* ارفعه على استضافة الموقع ليصبح متاحاً على رابط HTTPS عام مثل:
  `https://chem-exam.pages.dev/privacy-policy.html`

---

## 3. بناء حزمة الإصدار (AAB)
### الطريقة أ: عبر GitHub Actions (الموصى بها)
* بعد إضافة الأسرار، ادفع الوسم `v21.0.8` أو شغّل workflow **Android release** يدوياً، ثم نزّل:
  * `build/app/outputs/bundle/release/app-release.aab`
  * `build/debug-info/**`

### الطريقة ب: البناء محلياً
1. انسخ `signing/release.keystore` إلى `android/app/release.keystore`
2. انسخ `signing/key.properties` إلى `android/key.properties`
3. نفّذ:
   ```bash
   flutter pub get
   flutter build appbundle --release --obfuscate --split-debug-info=build/debug-info \
     --dart-define=BASE_URL="https://chem-exam.pages.dev" \
     --dart-define=GOOGLE_SERVER_CLIENT_ID="443004357905-otn3cnm0t16mjhsepuarlk6er59huurc.apps.googleusercontent.com" \
     --dart-define=SENTRY_DSN="" \
     --dart-define=PLAY_BUILD=true
   ```

---

## 4. بصمات SHA-1 في Firebase Console
* بصمة مفتاح الرفع (`release.keystore`) مضافة مسبقاً في Firebase Console (`chem-exam-288a9`):
  * **SHA-1:** `D5:2B:D5:82:FB:29:03:7D:3B:4D:FD:AD:9E:28:9E:DA:F1:F9:49:B2`
  * **SHA-256:** `44:12:96:69:3B:6A:0F:87:DA:89:F3:AA:0C:8E:18:38:5A:0D:1D:D9:B8:6B:4C:54:26:11:7E:A9:9C:8A:88:C4`
* **خطوة إلزامية بعد أول رفع على Google Play Console:**
  1. افتح **Setup → App integrity → App signing**.
  2. انسخ **App signing key certificate (SHA-1)** وأضفها في Firebase Console → Project Settings → Your apps (`com.imtihanani.app`).

---

## 5. بيانات بطاقة المتجر واستبيانات Google Play Console
* **ملف الحزمة:** ارفع `app-release.aab` في مسار **Internal Testing** وأرفق ملفات `build/debug-info` كـ **Deobfuscation symbols**.
* **الأيقونة (جاهزة):** `assets/images/icon-512.png`
* **المواد المطلوب إضافتها من طرفكم:** صورة العرض (`1024×500`) + لقطات الشاشة من التطبيق.
* **نصوص بطاقة المتجر (مقترحة وجاهزة للنسخ):**
  * **اسم التطبيق:** امتحاناني
  * **الوصف المختصر (70 حرفاً):** منصة امتحاناني للامتحانات الأونلاين، بنك الأسئلة، التحديات، والمساعد الذكي.
  * **الوصف الكامل:**
    > تطبيق «امتحاناني» هو منصة تعليمية متكاملة لإدارة الامتحانات وتسليم الإجابات والتصحيح والنتائج بأمان.
    >
    > أبرز المميزات:
    > • امتحانات أونلاين وتصحيح دقيق مع عرض المراجعة والشرح بعد التسليم.
    > • بنك أسئلة تفاعلي (اختيار من متعدد وأسئلة كتابية).
    > • تحديات ومسابقات بين الطلاب ولوحة متصدرين للمحافظات وأفضل 50 طالباً.
    > • مساعد ذكي للطلاب للإجابة عن الأسئلة الدراسية وشرح الحلول.
    > • تنبيهات فورية للامتحانات والنتائج والتحديات.
  * **البريد الإلكتروني للتواصل:** `zelam865r@gmail.com`
* **روابط الخصوصية وحذف الحساب:**
  * ضع رابط `https://chem-exam.pages.dev/privacy-policy.html` في خانة **Privacy Policy** وخانة **Delete account URL** داخل **Data Safety**.
* **ملخص Data Safety (وفق `docs/data-safety.md`):**
  * Collects user data: **Yes** | Encrypted in transit: **Yes** | Deletion request available: **Yes**
  * **Name** (Collected: Yes, Shared: No, Required: Yes — App functionality, Account management)
  * **Email address** (Collected: Yes, Shared: No, Required: Yes — Account management, Fraud prevention & security)
  * **Photos** (Collected: Yes, Shared: No, Required: No — App functionality)
  * **Device or other IDs / FCM** (Collected: Yes, Shared: No, Required: No — App functionality)
  * **Crash logs & Diagnostics** (Collected: Yes, Shared: No, Ephemeral: Yes, Required: No — App stability)
  * **Audio / Microphone:** لا يُرفع للخادم (استخدام محلي فقط)، لذا **Audio collected: No**.
* **الاستبيانات الإضافية:**
  * **Ads:** لا يحتوي التطبيق على إعلانات (**No, my app does not contain ads**).
  * **App Access:** وفّر حساب دخول تجريبي فعّال (كود دخول أو حساب Google تجريبي) لمراجعي Google Play.
  * **Content Rating & Target Audience:** أكمل الاستبيانين وفق الفئة التعليمية للطلاب.

---

## 6. الاختبار النهائي على جهاز أندرويد حقيقي
بعد النشر على **Internal Testing**، ثبّت التطبيق من رابط الاختبار وافحص:
1. تسجيل الدخول عبر **Google Sign-In**.
2. وصول **الإشعارات** (FCM).
3. صلاحيات **الكاميرا** و**الميكروفون**.
4. تبويب **المسابقات** وزر **أفضل 50**.
