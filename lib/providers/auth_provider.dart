import 'dart:async' show unawaited;

import '../repositories/auth_repository.dart';
import '../repositories/quiz_repository.dart';
import '../repositories/exam_repository.dart';
import '../screens/ai/ai_assistant_screen.dart';
import '../screens/quiz/online_quizzes_controller.dart';
import '../widgets/status_tag.dart';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/prefs_storage.dart';
import '../core/theme/theme_provider.dart';
import '../models/user_model.dart';
import '../services/notification_service.dart';
import '../core/utils/app_log.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repo;

  AuthProvider({AuthRepository? repository})
    : _repo = repository ?? AuthRepository.instance;

  UserModel? _user;
  int _timeOffsetMs = 0;
  String _botUsername = '';
  bool _booting = true;
  bool _disposed = false;
  String? _bootError;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  UserModel? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isBooting => _booting;
  String? get bootError => _bootError;
  String get botUsername => _botUsername;

  int nowMs() => DateTime.now().millisecondsSinceEpoch + _timeOffsetMs;

  void updateServerTime(int serverNowMs) {
    _timeOffsetMs = serverNowMs - DateTime.now().millisecondsSinceEpoch;
  }

  // Boot must not wait for native notification permission or token retrieval.
  // unbindUser clears its identity synchronously and checks the session on resume.
  Future<void> boot(ThemeProvider themeProvider) async {
    _booting = true;
    _bootError = null;
    _notify();

    try {
      await PrefsStorage.init();
      themeProvider.loadFromStorage();
      await _repo.initSession();
      final res = await _repo.boot();
      if (res['user'] is Map) {
        _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
        if (res['now'] is num) {
          updateServerTime((res['now'] as num).toInt());
        }
        _botUsername = (res['bot'] ?? '').toString();
        unawaited(themeProvider.syncFromServer());
        unawaited(
          NotificationService.instance.bindUser(
            _user!.code,
            role: _user!.role,
            gids: _user!.gids,
            province: _user!.prov,
          ),
        );
      } else {
        _user = null;
        QuizRepository.instance.clearPreload();
        unawaited(NotificationService.instance.unbindUser());
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        _user = null;
        QuizRepository.instance.clearPreload();
        unawaited(NotificationService.instance.unbindUser());
      } else {
        _user = null;
        _bootError = e.message;
      }
    } catch (e, st) {
      AppLog.error('auth.boot', e, st);
      _user = null;
      _bootError = 'تعذّر الاتصال بالخادم. تحقق من الإنترنت ثم أعد المحاولة.';
    }

    _booting = false;
    _notify();
  }

  Future<void> login(
    String code,
    String nameOrPassword,
    ThemeProvider themeProvider,
  ) async {
    final dv = PrefsStorage.getDeviceId();
    final res = await _repo.login({
      'c': code.trim(),
      'n': nameOrPassword.trim(),
      'd': dv,
    });
    if (res['user'] is! Map) throw ApiException('استجابة غير صالحة من الخادم');
    _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
    if (res['now'] is num) {
      updateServerTime((res['now'] as num).toInt());
    }
    _botUsername = (res['bot'] ?? '').toString();
    _bootError = null;
    _notify();
    unawaited(themeProvider.syncFromServer());
    unawaited(
      NotificationService.instance.bindUser(
        _user!.code,
        role: _user!.role,
        gids: _user!.gids,
        province: _user!.prov,
      ),
    );
  }

  Future<void> loginWithGoogle(
    ThemeProvider themeProvider, {
    String? prov,
  }) async {
    const webClientId =
        '443004357905-s0aa5tdmpbsp7f5iuagi4tnkj0m28gjv.apps.googleusercontent.com';
    final resolvedServerClientId = AppConfig.googleServerClientId.isNotEmpty
        ? AppConfig.googleServerClientId
        : webClientId;
    final gsi = GoogleSignIn(
      scopes: const ['email', 'profile'],
      clientId: kIsWeb ? webClientId : null,
      serverClientId: !kIsWeb ? resolvedServerClientId : null,
    );
    final account = await gsi.signIn();
    if (account == null) {
      throw ApiException('تم إلغاء تسجيل الدخول بحساب Google');
    }
    final auth = await account.authentication;
    final idToken = auth.idToken ?? '';
    final accessToken = auth.accessToken ?? '';
    if (idToken.isEmpty && accessToken.isEmpty) {
      throw ApiException('تعذّر الحصول على رمز التحقق من Google');
    }
    final dv = PrefsStorage.getDeviceId();
    final res = await _repo.loginWithGoogle({
      if (idToken.isNotEmpty) 'idToken': idToken,
      if (accessToken.isNotEmpty) 'accessToken': accessToken,
      'd': dv,
      if (prov != null && prov.isNotEmpty) 'prov': prov,
    });
    if (res['user'] is! Map) throw ApiException('استجابة غير صالحة من الخادم');
    _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
    if (res['now'] is num) {
      updateServerTime((res['now'] as num).toInt());
    }
    _botUsername = (res['bot'] ?? '').toString();
    _bootError = null;
    _notify();
    unawaited(themeProvider.syncFromServer());
    unawaited(
      NotificationService.instance.bindUser(
        _user!.code,
        role: _user!.role,
        gids: _user!.gids,
        province: _user!.prov,
      ),
    );
  }

  Future<void> loginAsGuest(ThemeProvider themeProvider) async {
    final dv = PrefsStorage.getDeviceId();
    final res = await _repo.loginAsGuest({'d': dv});
    if (res['user'] is! Map) throw ApiException('استجابة غير صالحة من الخادم');
    _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
    if (res['now'] is num) {
      updateServerTime((res['now'] as num).toInt());
    }
    _botUsername = '';
    _bootError = null;
    _notify();
  }

  Future<void> updateProfile({
    required String name,
    required String prov,
    String avatar = '',
    String? sph,
    String? pph,
  }) async {
    final code = _user?.code;
    final res = await _repo.updateProfile(
      name: name,
      prov: prov,
      avatar: avatar,
      sph: sph,
      pph: pph,
    );
    if (_disposed || code != _user?.code) throw StateError('تغير الحساب');
    if (res['user'] is! Map) throw StateError('تعذّر تأكيد حفظ الملف الشخصي');
    final updated = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
    if (updated.code.isEmpty ||
        (code != null && updated.code.toLowerCase() != code.toLowerCase())) {
      throw StateError('تعذّر مطابقة حساب الطالب');
    }
    _user = updated;
    _notify();
    unawaited(
      NotificationService.instance
          .syncTopics(updated.role, updated.gids, province: updated.prov)
          .catchError((Object e, StackTrace st) {
            AppLog.error('profile.topics', e, st);
          }),
    );
  }

  Future<void>? _refresh;
  UserModel? _refreshOwner;

  Future<void> refreshUser() {
    final owner = _user;
    if (_disposed || owner == null) return Future.value();
    if (_refresh != null && identical(_refreshOwner, owner)) return _refresh!;
    _refreshOwner = owner;
    late final Future<void> request;
    request = _refreshProfile(owner).whenComplete(() {
      if (identical(request, _refresh)) {
        _refresh = null;
        _refreshOwner = null;
      }
    });
    return _refresh = request;
  }

  Future<void> _refreshProfile(UserModel owner) async {
    try {
      final res = await _repo.boot();
      if (_disposed || !identical(owner, _user)) return;
      if (res['user'] is Map) {
        final fresh = UserModel.fromJson(
          Map<String, dynamic>.from(res['user']),
        );
        if (fresh.code != owner.code || fresh.role != owner.role) return;
        _user = fresh;
        if (res['now'] is num) {
          updateServerTime((res['now'] as num).toInt());
        }
        _notify();
        unawaited(
          NotificationService.instance.syncTopics(
            _user!.role,
            _user!.gids,
            province: _user!.prov,
          ),
        );
      }
    } catch (e, st) {
      AppLog.error('auth_provider', e, st);
    }
  }

  Future<void> logout(ThemeProvider themeProvider) async {
    QuizRepository.instance.clearPreload();
    await NotificationService.instance.unbindUser();
    try {
      await _repo.logout();
    } catch (e, st) {
      AppLog.error('auth_provider', e, st);
    }
    await _repo.clearSession();
    await PrefsStorage.clearUserSessionPrefs();
    ExamRepository.instance.invalidateExams();
    OnlineQuizzesController.clearStaticCaches();
    AiAssistantScreen.clearMessages();
    AuthImageCache.clear();
    themeProvider.clearOnLogout();
    _user = null;
    _botUsername = '';
    _bootError = null;
    _timeOffsetMs = 0;
    _notify();
  }

  Future<void> deleteAccount(ThemeProvider themeProvider) async {
    QuizRepository.instance.clearPreload();
    await NotificationService.instance.unbindUser();
    try {
      await _repo.deleteAccount();
    } catch (_) {
      final current = _user;
      if (!_disposed && current != null) {
        unawaited(
          NotificationService.instance.bindUser(
            current.code,
            role: current.role,
            gids: current.gids,
            province: current.prov,
          ),
        );
      }
      rethrow;
    }
    await _repo.clearSession();
    await PrefsStorage.clearUserSessionPrefs();
    ExamRepository.instance.invalidateExams();
    OnlineQuizzesController.clearStaticCaches();
    AiAssistantScreen.clearMessages();
    AuthImageCache.clear();
    themeProvider.clearOnLogout();
    _user = null;
    _botUsername = '';
    _bootError = null;
    _timeOffsetMs = 0;
    _notify();
  }

  Future<void> forceLogout(ThemeProvider themeProvider) async {
    if (_user == null) return;
    ExamRepository.instance.invalidateExams();
    OnlineQuizzesController.clearStaticCaches();
    AiAssistantScreen.clearMessages();
    AuthImageCache.clear();
    // الجلسة قد تكون منتهية (401) فـ /api/push/unregister قد يرفض،
    // لكن إلغاء اشتراك المواضيع محلياً يظل ضرورياً، والخادم ينظّف ملكية الرمز عند تسجيل دخول مستخدم جديد.
    QuizRepository.instance.clearPreload();
    await NotificationService.instance.unbindUser();
    themeProvider.clearOnLogout();
    _user = null;
    _botUsername = '';
    _timeOffsetMs = 0;
    try {
      await Future.wait([
        _repo.clearSession(),
        PrefsStorage.clearUserSessionPrefs(),
      ]);
    } finally {
      _notify();
    }
  }
}
