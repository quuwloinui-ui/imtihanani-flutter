import 'core/storage/mistake_notebook_service.dart';
import 'screens/vault/vault_round.dart';
import 'screens/vault/vault_screen.dart';

import 'dart:async' show unawaited;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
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
import 'widgets/brand_splash_screen.dart';

String? _initialRenewal;

Future<void> main() async {
  _initialRenewal = Uri.base.queryParameters['renew'];
  WidgetsFlutterBinding.ensureInitialized();

  RemoteErrorReporter.install();
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  if (sentryDsn.isNotEmpty) {
    await SentryFlutter.init((options) {
      options.dsn = sentryDsn;
      options.sendDefaultPii = false;
      options.beforeBreadcrumb = (_, __) => null;
      options.beforeSend = (event, hint) => SentryEvent(
        level: event.level,
        message: SentryMessage(
          event.throwable?.runtimeType.toString() ?? 'AppError',
        ),
      );
      options.tracesSampleRate = 0;
    });
  }

  // حماية شاملة من الأخطاء غير المتوقعة بحيث لا يتعطل التطبيق أثناء الامتحان
  FlutterError.onError = (details) {
    assert(() {
      FlutterError.presentError(details);
      return true;
    }());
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
  VaultInvite? _invite = VaultInvite.parse(
    Uri.base,
    baghdadDay(DateTime.now()),
  );
  bool _splashDone = false;
  AuthProvider? _boundAuth;
  String? _account;

  void _bindAccount() {
    if (!mounted) return;
    final code = _boundAuth?.user?.code;
    if (_account == code) return;
    _account = code;
    MistakeNotebookService.bindAccount(code);
    context.read<ChatProvider>().clear();
    context.read<UploadQueueProvider>().bindAccount(code);
    context.read<StudentExamsProvider>().bindAccount(code);
  }

  @override
  void dispose() {
    _boundAuth?.removeListener(_bindAccount);
    AuthRepository.instance.onUnauthorized = null;
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final theme = context.read<ThemeProvider>();
      _boundAuth = auth;
      auth.addListener(_bindAccount);
      AuthRepository.instance.onUnauthorized = () {
        auth.forceLogout(theme);
      };
      unawaited(
        NotificationService.instance.init().catchError((
          Object e,
          StackTrace st,
        ) {
          AppLog.error('notifications.init', e, st);
        }),
      );
      await auth.boot(theme);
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
      home: _invite != null
          ? VaultScreen(
              day: _invite!.day,
              profile: 'visitor',
              invite: _invite,
              onExit: () {
                if (mounted) setState(() => _invite = null);
              },
            )
          : Builder(
              builder: (context) => AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 360),
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
                child: auth.isBooting || !_splashDone
                    ? BrandSplashScreen(
                        onCompleted: () {
                          if (mounted && !_splashDone) {
                            setState(() => _splashDone = true);
                          }
                        },
                      )
                    : (auth.isLoggedIn
                          ? MainShell(renewalRef: _initialRenewal)
                          : LoginScreen(initialError: auth.bootError)),
              ),
            ),
    );
  }
}
