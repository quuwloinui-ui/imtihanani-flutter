import '../l10n/app_strings.dart';

class AppConfig {
  /// رابط الخادم (Cloudflare Worker) — مضبوط على نطاقك chem-exam.pages.dev
  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'https://chem-exam.pages.dev',
  );

  /// معرّف OneSignal للإشعارات المنبثقة الفورية (اختياري — اتركه فارغاً أو ضع App ID)
  /// معرّف عميل Google OAuth للتحقق من تسجيل الدخول بحساب Google (اختياري)
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '443004357905-s0aavhuk16v37g7f40i46572r44v9t3l.apps.googleusercontent.com',
  );

  static const String oneSignalAppId = String.fromEnvironment(
    'ONESIGNAL_APP_ID',
    defaultValue: '',
  );

  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.0+45',
  );

  static const String appName = AppStrings.appName;
  static const String appSubtitle = 'ادخل بكودك وابدأ امتحانك';
  static const String developerHandle = 'Mostfa20030';
}
