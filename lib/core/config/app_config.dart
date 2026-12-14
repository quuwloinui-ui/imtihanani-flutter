import '../l10n/app_strings.dart';

class AppConfig {
  /// رابط الخادم (Cloudflare Worker) — مضبوط على نطاقك chem-exam.pages.dev
  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'https://chem-exam.pages.dev',
  );

  /// معرّف عميل Google OAuth للتحقق من تسجيل الدخول بحساب Google (اختياري)
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '443004357905-s0aa5tdmpbsp7f5iuagi4tnkj0m28gjv.apps.googleusercontent.com',
  );

  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '21.0.8+46',
  );

  static const bool isPlayBuild = bool.fromEnvironment(
    'PLAY_BUILD',
    defaultValue: false,
  );

  static const String appName = AppStrings.appName;
  static const String appSubtitle = 'ادخل بكودك وابدأ امتحانك';
  static const String developerHandle = 'Mostfa20030';
}
