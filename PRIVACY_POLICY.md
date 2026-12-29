# سياسة الخصوصية — تطبيق امتحاناتي (Imtihanani)
آخر تحديث: ديسمبر 2026

يحترم تطبيق **امتحاناتي** خصوصية المستخدمين ويلتزم بحماية بياناتهم وفق معايير Google Play.

## 1. البيانات التي نجمعها
- **حالة قراءة الرسائل** نحفظ مع الرسالة ما إذا عُرضت نسختها الحالية للطرف الآخر في المحادثة. تظهر للمرسل علامتان بعد تأكيد القراءة. في المجموعات تعنيان أن عضواً آخر واحداً على الأقل شاهدها. لا يتضمّن إيصال القراءة اسم القارئ أو وقت القراءة.
- **الاسم الكامل وعنوان البريد الإلكتروني (Google Sign-In):** يُستخدم لإنشاء حساب الطالب، التحقق من الهوية، وإدارة فترة التجربة المجانية والاشتراك.
- **صور أوراق الإجابات والأسئلة:** يرفعها الطالب طوعاً لتسليم الامتحانات أو لاستخدام المساعد الذكي في تصحيح الأسئلة.
- **معرّف الإشعارات (Firebase Cloud Messaging / FCM Push Token):** يُستخدم حصراً لإرسال تنبيهات الامتحانات، النتائج، الدردشة، وتحديات المسابقات.
- **المحافظة ونتائج المسابقات:** لتحديد الترتيب في لوحة المتصدرين والمطابقة في التحديات.
- **الصلاحيات الصوتية (الميكروفون):** يُستخدم الميكروفون محلياً على جهاز الطالب فقط لتسجيل صوته أثناء المراجعة الذاتية أو لإدخال الأسئلة صوتياً عبر خدمة النظام؛ ولا يتم رفع الملفات الصوتية أو تخزينها على خوادمنا.
- **تقارير الأعطال والتشخيص غير الشخصية (`client-error` وSentry):** تُرسل عند حدوث عطل تقني في وضع الإصدار لتحسين استقرار التطبيق وتشخيص الأخطاء دون تضمين بيانات شخصية حساسة.

## 2. استخدام البيانات ومشاركتها
- لا نبيع أو نؤجر بيانات المستخدمين لأي جهة خارجية، ولا نعرض إعلانات مخصصة.
- تُرسل الصور أو النصوص المقدَّمة إلى المساعد الذكي إلى واجهة **Gemini API** للمعالجة التعليمية فقط.
- تُحفظ البيانات في خوادم مؤمنة (Cloudflare Workers وGoogle Cloud Firestore وCloudflare R2) مع تشفير النقل عبر HTTPS.

## 3. الاحتفاظ بالبيانات وحذف الحساب
- يُحتفظ ببيانات الحساب طوال فترة استخدام الطالب للتطبيق، وبحد أقصى مقترح 60 يوماً لصور التسليمات بعد انتهاء الامتحان، ويُحذف رمز الإشعارات (FCM Token) فوراً عند تسجيل الخروج أو حذف الحساب أو عند انتهاء صلاحيته.
- **الحذف الفوري من داخل التطبيق:** يمكن للطالب حذف حسابه وبياناته (التسليمات وصورها، الرسائل، الاعتراضات، نتائج المسابقات، وطلبات الاشتراك والصداقة) نهائياً من داخل التطبيق عبر: **حسابي ← حذف الحساب** (`POST /api/account/delete`)، مع إخفاء اسمه في تحديات المسابقات وغرف الدراسة.
- **طلب حذف الحساب من خارج التطبيق:** في حال عدم القدرة على الدخول إلى التطبيق، يمكن إرسال طلب حذف الحساب والبيانات المرتبطة به عبر البريد الإلكتروني `zelam865r@gmail.com` مع ذكر البريد الإلكتروني المسجّل في Google، وسيتم تنفيذ الحذف خلال مدة أقصاها 7 أيام عمل.
- **ما يُحتفظ به بعد الحذف:** يُحتفظ فقط بتجزئة تشفيرية غير قابلة للعكس (`SHA-256`) لمعرّف Google (`trial_guard`) مع حالة التجربة والاشتراك لمنع تكرار التجربة المجانية أو استغلال الحذف.

## 4. جهة التواصل
للاستفسارات أو طلبات الخصوصية وحذف البيانات:
- البريد الإلكتروني: `zelam865r@gmail.com`
- تليكرام الإدارة: `@Mostfai0`

---

# Privacy Policy — Imtihanani App
Last Updated: December 2026

**Imtihanani** respects user privacy and protects personal data in compliance with Google Play policies.

## 1. Data We Collect
- **Full Name & Google Email Address (via Google Sign-In):** Used for account creation, authentication, and managing the 3-hour free trial and monthly subscription.
- **Answer Sheet & Question Images:** Uploaded voluntarily by the student for exam submissions or AI study assistance.
- **Notification Identifier (Firebase Cloud Messaging / FCM Push Token):** Used strictly to deliver exam reminders, grading results, chat alerts, and quiz challenge notifications.
- **Governorate & Quiz Scores:** Used for the monthly leaderboard and challenge matchmaking.
- **Microphone Access (Audio):** Used locally on the student's device only for self-practice voice playback and on-device speech-to-text input. Audio recordings are **not** uploaded to or stored on our servers.
- **Non-Personal Crash & Diagnostics Reports (`client-error` & Sentry):** Sent in release mode on technical errors to monitor stability and diagnose crashes without personal identifiers.

## 2. How We Use & Share Data
- We do **not** sell or rent user data to third parties, and we do not show personalized ads.
- Content submitted to the AI assistant is processed via **Gemini API** solely for educational assistance.
- All data is transmitted over HTTPS and stored securely in Cloudflare Workers, Google Cloud Firestore, and Cloudflare R2.

## 3. Data Retention & Account Deletion
- Account data is retained while the account is active (with a recommended 60-day retention policy for exam page images). The FCM push token is deleted immediately upon logout, account deletion, or token expiration.
- **In-App Account Deletion:** Users can permanently delete their account and records (exam submissions and images, messages, objections, quiz scores, and subscription/friend requests) at any time from inside the app via **Account (حسابي) → Delete Account (حذف الحساب)** (`POST /api/account/delete`), with names anonymized in challenge and study-room histories.
- **Web / External Deletion Request:** If you no longer have access to the app, you may request permanent deletion of your account and associated data by emailing `zelam865r@gmail.com` from or referencing your registered Google email address; requests are processed within 7 business days.
- **Retained After Deletion:** Only a one-way cryptographic `SHA-256` hash of the Google account identifier (`trial_guard`) with trial/subscription status is retained to prevent free-trial abuse.

## 4. Contact
For privacy inquiries or data deletion requests:
- Email: `zelam865r@gmail.com`
- Telegram: `@Mostfai0`
