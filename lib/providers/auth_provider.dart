import '../repositories/auth_repository.dart';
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
  String? _bootError;

  UserModel? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isBooting => _booting;
  String? get bootError => _bootError;
  String get botUsername => _botUsername;

  int nowMs() => DateTime.now().millisecondsSinceEpoch + _timeOffsetMs;

  void updateServerTime(int serverNowMs) {
    _timeOffsetMs = serverNowMs - DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> boot(ThemeProvider themeProvider) async {
    _booting = true;
    _bootError = null;
    notifyListeners();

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
        themeProvider.syncFromServer();
        NotificationService.instance.bindUser(_user!.code);
      } else {
        _user = null;
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        _user = null;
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
    notifyListeners();
  }

  Future<void> login(
      String code, String nameOrPassword, ThemeProvider themeProvider) async {
    final dv = PrefsStorage.getDeviceId();
    final res = await _repo.login({
      'c': code.trim(),
      'n': nameOrPassword.trim(),
      'd': dv,
    });
    _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
    if (res['now'] is num) {
      updateServerTime((res['now'] as num).toInt());
    }
    _botUsername = (res['bot'] ?? '').toString();
    _bootError = null;
    notifyListeners();
    themeProvider.syncFromServer();
    NotificationService.instance.bindUser(_user!.code);
  }

  Future<void> loginWithGoogle(ThemeProvider themeProvider,
      {String? prov}) async {
    const webClientId =
        '443004357905-s0aavhuk16v37g7f40i46572r44v9t3l.apps.googleusercontent.com';
    final effectiveClientId = AppConfig.googleServerClientId.isNotEmpty
        ? AppConfig.googleServerClientId
        : webClientId;
    final gsi = GoogleSignIn(
      scopes: const ['email', 'profile'],
      clientId: kIsWeb ? effectiveClientId : null,
      serverClientId: (!kIsWeb && AppConfig.googleServerClientId.isNotEmpty)
          ? AppConfig.googleServerClientId
          : null,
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
    _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
    if (res['now'] is num) {
      updateServerTime((res['now'] as num).toInt());
    }
    _botUsername = (res['bot'] ?? '').toString();
    _bootError = null;
    notifyListeners();
    themeProvider.syncFromServer();
    NotificationService.instance.bindUser(_user!.code);
  }

  Future<void> loginAsGuest(ThemeProvider themeProvider) async {
    final dv = PrefsStorage.getDeviceId();
    final res = await _repo.loginAsGuest({'d': dv});
    _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
    if (res['now'] is num) {
      updateServerTime((res['now'] as num).toInt());
    }
    _botUsername = '';
    _bootError = null;
    notifyListeners();
  }

  Future<void> updateProfile({
    required String name,
    required String prov,
    String avatar = '',
  }) async {
    final res = await _repo.updateProfile(name: name, prov: prov, avatar: avatar);
    if (res['user'] is Map) {
      _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
      notifyListeners();
    }
  }

  Future<void> refreshUser() async {
    try {
      final res = await _repo.boot();
      if (res['user'] is Map) {
        _user = UserModel.fromJson(Map<String, dynamic>.from(res['user']));
        if (res['now'] is num) {
          updateServerTime((res['now'] as num).toInt());
        }
        notifyListeners();
      }
    } catch (e, st) {
      AppLog.error('auth_provider', e, st);
    }
  }

  Future<void> logout(ThemeProvider themeProvider) async {
    try {
      await _repo.logout();
    } catch (e, st) {
      AppLog.error('auth_provider', e, st);
    }
    await _repo.clearSession();
    await PrefsStorage.clearUserSessionPrefs();
    NotificationService.instance.unbindUser();
    themeProvider.clearOnLogout();
    _user = null;
    _botUsername = '';
    _bootError = null;
    notifyListeners();
  }

  Future<void> deleteAccount(ThemeProvider themeProvider) async {
    await _repo.deleteAccount();
    await _repo.clearSession();
    await PrefsStorage.clearUserSessionPrefs();
    NotificationService.instance.unbindUser();
    themeProvider.clearOnLogout();
    _user = null;
    _botUsername = '';
    _bootError = null;
    notifyListeners();
  }

  void forceLogout(ThemeProvider themeProvider) {
    if (_user == null) return;
    _repo.clearSession();
    PrefsStorage.clearUserSessionPrefs();
    NotificationService.instance.unbindUser();
    themeProvider.clearOnLogout();
    _user = null;
    notifyListeners();
  }
}
