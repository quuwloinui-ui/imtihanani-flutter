# المرحلة 0 — تشغيل النسخة المعدلة

استخدم Flutter 3.50.3 وNode.js 22 كما في CI. أبقِ ملف القفل وشغّل الأوامر من جذر المشروع.

```sh
flutter pub get
dart analyze
flutter test
flutter build web --release
cd backend_addon
npm ci --no-audit --no-fund
npm run build
npm test
npm run typecheck
```

## نشر الويب

- يجهّز worker-deploy.yml مجلد pages-dist من ناتج Flutter وملف _worker.js فقط. احتفظ بمجلد canvaskit. لا ترفع مجلد backend_addon كاملًا.
- عيّن في GitHub Actions السر WEBHOOK_SECRET مطابقًا لسر العامل. اترك BASE_URL فارغًا لاستخدام https://chem-exam.pages.dev أو عيّن عنوان HTTPS الموثوق للمشروع. لا يرسل الفحص المفتاح عند إعادة التوجيه. استخدم إعدادات Cloudflare الموجودة للمشروع ومفاتيح النشر المعتادة.
- يتطلب فحص الصحة نجاح Firestore وFCM ووجود WEBHOOK_SECRET وSESSION_SECRET في العامل. عند فشل الفحص بعد النشر يتوقف المسار بعلامة فشل ولا يتراجع تلقائيًا عن النشر.
- عند تخصيص أصل API خارجي أضفه بدقة إلى connect-src في web/_headers ومعالج العامل 31 ثم أعد بناء العامل. يتحقق مسار النشر من تطابق السياستين.

## iOS

عيّن السر GOOGLE_SERVICE_INFO_PLIST_BASE64 بمحتوى ملف GoogleService-Info.plist الخاص بحزمة com.imtihanani.app مشفرًا بصيغة Base64. يتولى سير الإصدار الاستعادة والتحقق. للبناء المحلي على macOS ضع الملف في ios/Runner ثم شغّل ما يلي من جذر المشروع.

```sh
python3 ios/google_config.py
flutter build ios --release --no-codesign
python3 ios/google_config.py build/ios/iphoneos/Runner.app
```

يتحقق البرنامج من تطابق CLIENT_ID وREVERSED_CLIENT_ID ومعرّف الحزمة ويولّد إعداد Xcode محليًا. تحقق من الدخول والإشعارات على جهاز موقّع قبل الإطلاق. ناتج سير iOS الحالي غير موقّع.

## المحتوى والأداء

تُحمّل الشاشات التي تعتمد على البنك بياناته عند فتحها. لم تتغير نصوص الأسئلة والإجابات الباقية. يحفظ originalIndex رقم الفهرس الأصلي ابتداءً من الصفر عند تغيّره لحماية المعرّفات السابقة. تشير needsEducationalReview إلى الإجابات الثلاث عشرة التي نصها «واجب». لم تُصحّح الإجابات تلقائيًا.

حُفظت مخططات النحو الأصلية في المصدر فقط. يضم التطبيق نسختي preview وdetail، بحد أقصى 960 و4096 بكسل للضلع الأطول. تُطلب الثانية عند التكبير. قاعدة المعرفة SQLite مخصصة لـ Android وiOS.
