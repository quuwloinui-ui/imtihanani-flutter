import 'dart:ui';
import 'package:flutter/material.dart';
import 'core/data/ministerial_questions_2027.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'core/config/app_config.dart';
import 'core/navigation/app_nav.dart';
import 'core/utils/app_log.dart';
import 'core/utils/remote_error_reporter.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/student_exams_provider.dart';
import 'providers/dream_radar_provider.dart';
import 'repositories/auth_repository.dart';
import 'providers/chat_provider.dart';
import 'providers/upload_queue_provider.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/notification_service.dart';
import 'widgets/net_banner.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  RemoteErrorReporter.install();
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  if (sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = sentryDsn;
        options.tracesSampleRate = 0;
      },
    );
  }

  // حماية شاملة من الأخطاء غير المتوقعة بحيث لا يتعطل التطبيق أثناء الامتحان
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLog.error('flutter', details.exception, details.stack);
    if (sentryDsn.isNotEmpty) {
      Sentry.captureException(details.exception, stackTrace: details.stack);
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.error('platform', error, stack);
    if (sentryDsn.isNotEmpty) {
      Sentry.captureException(error, stackTrace: stack);
    }
    return true; // نمنع الإغلاق المفاجئ أثناء الامتحان مع تسجيل الخطأ
  };

  ErrorWidget.builder = (details) => const Material(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'حدث خطأ غير متوقع في العرض. اسحب للتحديث أو أعد فتح الصفحة.',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );

  await ensureMinisterialQuestionsLoaded();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => UploadQueueProvider()),
        ChangeNotifierProvider(create: (_) => StudentExamsProvider()),
        ChangeNotifierProvider(create: (_) => DreamRadarProvider()),
      ],
      child: const ImtihananiApp(),
    ),
  );
}

class ImtihananiApp extends StatefulWidget {
  const ImtihananiApp({super.key});

  @override
  State<ImtihananiApp> createState() => _ImtihananiAppState();
}

class _ImtihananiAppState extends State<ImtihananiApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final theme = context.read<ThemeProvider>();
      final uq = context.read<UploadQueueProvider>();
      AuthRepository.instance.onUnauthorized = () {
        auth.forceLogout(theme);
      };
      NotificationService.instance.init().catchError((Object e, StackTrace st) {
        AppLog.error('notifications.init', e, st);
      });
      await auth.boot(theme);
      if (!mounted) return;
      if (auth.isLoggedIn) {
        uq.restoreQueue();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();
    final customHex = themeProv.themeHex.isEmpty ? null : themeProv.themeHex;

    return MaterialApp(
      navigatorKey: AppNav.navigatorKey,
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'IQ'),
      supportedLocales: const [Locale('ar', 'IQ'), Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: themeProv.themeMode,
      theme: AppTheme.buildTheme(Brightness.light, customHex),
      darkTheme: AppTheme.buildTheme(Brightness.dark, customHex),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              const NetBanner(),
              Expanded(child: child ?? const SizedBox.shrink()),
            ],
          ),
        );
      },
      home: auth.isBooting
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : (auth.isLoggedIn
              ? const MainShell()
              : LoginScreen(initialError: auth.bootError)),
    );
  }
}
