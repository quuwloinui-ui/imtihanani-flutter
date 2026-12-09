# سياسة الخصوصية — تطبيق امتحاناني (Imtihanani)
آخر تحديث: ديسمبر 2026

يحترم تطبيق **امتحاناني** خصوصية المستخدمين ويلتزم بحماية بياناتهم وفق معايير Google Play.

## 1. البيانات التي نجمعها
- **الاسم الكامل وعنوان البريد الإلكتروني (Google Sign-In):** يُستخدم لإنشاء حساب الطالب، التحقق من الهوية، وتفعيل فترة التجربة المجانية والاشتراك.
- **صور أوراق الإجابات والأسئلة:** يرفعها الطالب طوعاً لتسليم الامتحانات أو لاستخدام المساعد الذكي في تصحيح الأسئلة.
- **معرّف الإشعارات (OneSignal / Push Token):** يُستخدم حصراً لإرسال تنبيهات الامتحانات، النتائج، وتحديات المسابقات.
- **المحافظة ونتائج المسابقات:** لتحديد الترتيب في لوحة المتصدرين والمطابقة في التحديات.

## 2. استخدام البيانات ومشاركتها
- لا نبيع أو نؤجر بيانات المستخدمين لأي جهة خارجية.
- تُرسل الصور أو النصوص المرسلة إلى المساعد الذكي إلى واجهة Gemini API للمعالجة التعليمية فقط، ولا تُستخدم لإعلانات مخصصة.
- تُحفظ البيانات في خوادم مؤمنة (Cloudflare Workers + Google Cloud Firestore) مع تشفير النقل عبر HTTPS.

## 3. الاحتفاظ بالبيانات وحذف الحساب
- يُحتفظ ببيانات الحساب طوال فترة استخدام الطالب للتطبيق، وبحد أقصى مقترح 60 يوماً لصور التسليمات بعد انتهاء الامتحان.
- **حق الحذف الفوري:** يمكن للطالب حذف حسابه وبياناته الشخصية نهائياً في أي وقت من داخل التطبيق عبر: **حسابي ← حذف الحساب** (نقطة النهاية `POST /api/account/delete`).

## 4. جهة التواصل
للاستفسارات أو طلبات الخصوصية وحذف البيانات:
- تليكرام الإدارة: `@Mostfai0`

---

# Privacy Policy — Imtihanani App
Last Updated: December 2026

**Imtihanani** respects user privacy and protects personal data in compliance with Google Play policies.

## 1. Data We Collect
- **Full Name & Google Email Address (via Google Sign-In):** Used for account creation, authentication, and managing the 3-hour free trial and monthly subscription.
- **Answer Sheet & Question Images:** Uploaded voluntarily by the student for exam submissions or AI study assistance.
- **Notification Identifier (OneSignal Push Token):** Used strictly to deliver exam reminders, grading results, and quiz challenge notifications.
- **Governorate & Quiz Scores:** Used for the monthly leaderboard and challenge matchmaking.

## 2. How We Use & Share Data
- We do **not** sell or rent user data to third parties, and we do not show personalized ads.
- Content submitted to the AI assistant is processed via Gemini API solely for educational assistance.
- All data is transmitted over HTTPS and stored securely in Cloudflare Workers and Google Cloud Firestore.

## 3. Data Retention & Account Deletion
- Account data is retained while the account is active (with a recommended 60-day retention policy for exam page images).
- **In-App Account Deletion:** Users can permanently delete their account and personal records at any time from inside the app via **Account (حسابي) → Delete Account (حذف الحساب)** (`POST /api/account/delete`).

## 4. Contact
For privacy inquiries or data deletion requests, contact the administrator on Telegram: `@Mostfai0`.
