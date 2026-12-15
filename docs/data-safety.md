# Google Play Data Safety Form Mapping (`docs/data-safety.md`)

هذا الملف يطابق إجابات نموذج **Data Safety** في Google Play Console لتطبيق **امتحاناني**:

| السؤال في Google Play Console | الإجابة المعتمدة |
|---|---|
| Does your app collect or share any of the required user data types? | **Yes** (Collects data for app functionality & stability; does not sell or share for ads) |
| Is all of the user data collected by your app encrypted in transit? | **Yes** (`HTTPS` إجباري، `android:usesCleartextTraffic="false"`) |
| Do you provide a way for users to request that their data is deleted? | **Yes** — داخل التطبيق: **حسابي ← حذف الحساب** (`POST /api/account/delete`)، وعبر البريد `zelam865r@gmail.com` |

## أنواع البيانات المجمعة (Data Types)
1. **Personal info → Name**
   - Collected: Yes | Shared: No | Ephemeral: No | Required: Yes
   - Purpose: App functionality, Account management
2. **Personal info → Email address** (من تسجيل الدخول عبر Google)
   - Collected: Yes | Shared: No | Ephemeral: No | Required: Yes
   - Purpose: Account management, Fraud prevention & security
3. **Photos and videos → Photos** (صور أوراق الإجابة والأسئلة)
   - Collected: Yes | Shared: No (تُعالج تعليمياً عبر مزوّد الخدمة Gemini API ولا تُشارك لطرف ثالث إعلاني) | Ephemeral: No | Required: No (User-initiated)
   - Purpose: App functionality (Exam submission & AI grading)
4. **Device or other IDs → Device or other IDs** (معرّف إشعارات Firebase Cloud Messaging / FCM)
   - Collected: Yes | Shared: No | Ephemeral: No | Required: No
   - Purpose: App functionality (Push notifications)
5. **App info and performance → Crash logs & Diagnostics** (`/api/client-log` وSentry بدون بيانات شخصية)
   - Collected: Yes | Shared: No | Ephemeral: Yes | Required: No
   - Purpose: Analytics / App stability

> **ملاحظة حول الميكروفون (`RECORD_AUDIO`):** التسجيل الصوتي للمراجعة الذاتية يُحفظ محلياً في مجلد الجهاز المؤقت فقط ولا يُرفع للخادم، لذلك لا يُصنّف كبيانات مجمّعة (Audio collected: No).
