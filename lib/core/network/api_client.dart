import '../l10n/app_strings.dart';

import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../utils/io_helper.dart';
import 'api_gateway.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiClient implements ApiGateway {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  Dio? _dio;
  Dio get dio => _dio!;
  VoidCallback? onUnauthorized;
  bool _unauthorizedInFlight = false;
  Future<void>? _initFuture;
  final Random _rng = Random();
  final Map<String, Future<Map<String, dynamic>>> _inFlightGets = {};
  final Map<String, Future<Map<String, dynamic>>> _inFlightPosts = {};
  final Map<String, ({Map<String, dynamic> data, DateTime exp})> _getCache = {};
  int _cacheEpoch = 0;
  int _sessionEpoch = 0;

  void _checkSession(int epoch) {
    if (epoch != _sessionEpoch) {
      throw ApiException(AppStrings.sessionExpired, 401);
    }
  }

  static bool _isCacheableGet(String path) {
    if (path.contains('fresh=1')) return false;
    final clean = path.split('?').first;
    return clean == 'friends' ||
        clean == 'challenges' ||
        clean == 'news' ||
        clean == 'bank/qa' ||
        clean == 'quiz/leaderboard' ||
        clean == 'quiz/monthly-leaderboard' ||
        clean == 'study-rooms' ||
        clean == 'subscription/status';
  }

  /// آمن عند الاستدعاء المتزامن من أكثر من مكان (يُنفَّذ مرة واحدة فقط)
  Future<void> init() =>
      _initFuture ??= _doInit().catchError((Object e, StackTrace st) {
        _initFuture = null;
        Error.throwWithStackTrace(e, st);
      });

  Future<void> _doInit() async {
    final instance = Dio(
      BaseOptions(
        baseUrl: '${AppConfig.baseUrl.replaceAll(RegExp(r'/+$'), '')}/api/',
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 20),
        headers: {
          'content-type': 'application/json',
          if (AppConfig.isPlayBuild) 'X-Play-Build': '1',
        },
        validateStatus: (s) => s != null && s < 600,
      ),
    );

    await configurePersistentCookies(instance);
    _dio = instance;
  }

  void _triggerUnauthorized() {
    if (_unauthorizedInFlight) return;
    _unauthorizedInFlight = true;
    try {
      onUnauthorized?.call();
    } finally {
      Future.delayed(const Duration(seconds: 2), () {
        _unauthorizedInFlight = false;
      });
    }
  }

  Future<void> clearCookies() async {
    _unauthorizedInFlight = false;
    _cacheEpoch++;
    _getCache.clear();
    _sessionEpoch++;
    _inFlightGets.clear();
    _inFlightPosts.clear();
    await clearPersistentCookies();
  }

  /// طلبات القراءة GET مع إعادة محاولة آمنة (429 / 5xx / انقطاع مؤقت) لتفادي أخطاء الضغط العالي
  @override
  Future<Map<String, dynamic>> get(String path) {
    if (_isCacheableGet(path)) {
      final hit = _getCache[path];
      if (hit != null && hit.exp.isAfter(DateTime.now())) {
        return Future.value(hit.data);
      }
    }
    final epoch = _cacheEpoch;
    final inFlightKey = '$epoch|$path';
    final existing = _inFlightGets[inFlightKey];
    if (existing != null) return existing;
    final fut = _doGet(path).then((res) {
      if (_isCacheableGet(path) && epoch == _cacheEpoch) {
        if (_getCache.length > 60) _getCache.clear();
        _getCache[path] = (
          data: res,
          exp: DateTime.now().add(const Duration(seconds: 10)),
        );
      }
      return res;
    });
    final tracked = fut.whenComplete(() {
      _inFlightGets.remove(inFlightKey);
    });
    _inFlightGets[inFlightKey] = tracked;

    return tracked;
  }

  Future<Map<String, dynamic>> _doGet(String path) async {
    final session = _sessionEpoch;
    await init();
    _checkSession(session);
    for (int attempt = 0; attempt < 3; attempt++) {
      try {
        _checkSession(session);
        final res = await dio.get(path);
        final status = res.statusCode ?? 500;
        if ((status == 429 || status >= 500) && attempt < 2) {
          await Future.delayed(
            Duration(milliseconds: 150 * (1 << attempt) + _rng.nextInt(120)),
          );
          continue;
        }
        _checkSession(session);
        return _handleResponse(path, res);
      } on DioException catch (e) {
        if (attempt < 2 &&
            (e.type == DioExceptionType.connectionTimeout ||
                e.type == DioExceptionType.receiveTimeout ||
                e.type == DioExceptionType.connectionError)) {
          await Future.delayed(
            Duration(milliseconds: 150 * (1 << attempt) + _rng.nextInt(120)),
          );
          continue;
        }
        throw ApiException(AppStrings.connectionError);
      }
    }
    throw ApiException('تعذّر الاتصال بالخادم');
  }

  /// عمليات الكتابة POST لا يُعاد إرسالها تلقائياً لمنع التكرار
  @override
  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) {
    String key;
    try {
      key = '$path|${jsonEncode(body ?? const <String, dynamic>{})}';
    } catch (_) {
      return Future.error(ApiException('بيانات الطلب غير صالحة'));
    }
    final existing = _inFlightPosts[key];
    if (existing != null) return existing;
    // Receipt writes affect only the uncached message feed. Preserve unrelated
    // in-flight reads and existing cache lifetimes while scrolling a chat.
    if (path != 'chat/read') {
      _cacheEpoch++;
      _getCache.clear();
    }
    final fut = _doPost(path, body);
    late final Future<Map<String, dynamic>> tracked;
    tracked = fut.whenComplete(() {
      if (identical(_inFlightPosts[key], tracked)) _inFlightPosts.remove(key);
    });
    _inFlightPosts[key] = tracked;
    return tracked;
  }

  Future<Map<String, dynamic>> _doPost(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final session = _sessionEpoch;
    await init();
    _checkSession(session);
    try {
      final res = await dio.post(path, data: body ?? <String, dynamic>{});
      _checkSession(session);
      return _handleResponse(path, res);
    } on DioException {
      throw ApiException(AppStrings.connectionError);
    }
  }

  @override
  Future<Map<String, dynamic>> postBytes(
    String path,
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
    _cacheEpoch++;
    _getCache.clear();
    final session = _sessionEpoch;
    await init();
    _checkSession(session);
    try {
      final res = await dio.post(
        path,
        data: kIsWeb ? bytes : Stream.fromIterable([bytes]),
        options: Options(
          headers: {
            'content-type': contentType,
            if (!kIsWeb) 'content-length': bytes.length,
          },
        ),
      );
      _checkSession(session);
      return _handleResponse(path, res);
    } on DioException {
      throw ApiException('تعذّر رفع الملف. تحقق من الإنترنت.');
    }
  }

  @override
  Future<Uint8List> getBytes(String path) async {
    final session = _sessionEpoch;
    await init();
    _checkSession(session);
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        _checkSession(session);
        final res = await dio.get<List<int>>(
          path,
          options: Options(responseType: ResponseType.bytes),
        );
        _checkSession(session);
        if (res.statusCode == 401 &&
            !path.startsWith('login') &&
            !path.startsWith('client-log')) {
          _triggerUnauthorized();
          throw ApiException(AppStrings.sessionExpired, 401);
        }
        if ((res.statusCode == 429 || (res.statusCode ?? 500) >= 500) &&
            attempt == 0) {
          await Future.delayed(Duration(milliseconds: 450 + _rng.nextInt(250)));
          continue;
        }
        if (res.statusCode == null ||
            res.statusCode! >= 400 ||
            res.data == null) {
          throw ApiException('خطأ ${res.statusCode ?? ""}', res.statusCode);
        }
        return Uint8List.fromList(res.data!);
      } on DioException {
        if (attempt == 0) {
          await Future.delayed(const Duration(milliseconds: 500));
          continue;
        }
        throw ApiException('تعذّر تحميل الصورة. تحقق من الإنترنت.');
      }
    }
    throw ApiException('تعذّر تحميل الصورة');
  }

  Map<String, dynamic> _handleResponse(String path, Response res) {
    final status = res.statusCode ?? 500;
    final data = res.data;
    final map = data is Map<String, dynamic>
        ? data
        : (data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{});

    if (status == 401 &&
        !path.startsWith('login') &&
        !path.startsWith('client-log')) {
      _triggerUnauthorized();
      throw ApiException(AppStrings.sessionExpired, 401);
    }
    if (status >= 400) {
      final err = map['error']?.toString() ?? 'خطأ $status';
      throw ApiException(err, status);
    }
    return map;
  }
}
