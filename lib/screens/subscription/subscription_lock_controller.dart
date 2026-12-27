import 'package:flutter/foundation.dart';

import '../../core/utils/app_log.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';

class SubscriptionLockController extends ChangeNotifier {
  SubscriptionLockController({
    required this.authProvider,
    required this.onMessage,
    AuthRepository? repository,
  }) : _repository = repository ?? AuthRepository.instance;

  final AuthProvider authProvider;
  final void Function(String message, {bool isError}) onMessage;
  final AuthRepository _repository;

  String renewalRef='';
  bool refreshing = false;
  bool redeeming = false;
  List<Map<String, dynamic>> requests = [];
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadStatus() async {
    try {
      final res = await _repository.subscriptionStatus();
      if (_disposed) return;
      renewalRef=(res['renewalRef']??'').toString();
      requests = ((res['requests'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      _notify();
    } catch (e, st) {
      AppLog.error('subscription.loadStatus', e, st);
    }
  }

  Future<void> refresh() async {
    refreshing = true;
    _notify();
    try {
      await authProvider.refreshUser();
      await loadStatus();
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return;
    } finally {
      if (!_disposed) {
        refreshing = false;
        _notify();
      }
    }
    if (_disposed) return;
    final st = authProvider.user?.subStatus ?? '';
    if (st == 'active') {
      onMessage('تم تفعيل اشتراكك الشهري بنجاح! 🎉');
    } else if (st == 'trial') {
      onMessage(
        'حسابك في فترة التجربة المجانية (3 ساعات) — أدخل رمز التفعيل للاشتراك الشهري',
      );
    } else {
      onMessage(
        'لا يزال الاشتراك بانتظار موافقة المدير أو إدخال الرمز',
        isError: true,
      );
    }
  }

  Future<bool> redeemCode(String code) async {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.isEmpty) {
      onMessage('يرجى إدخال رمز التفعيل الذي أرسله لك المدير', isError: true);
      return false;
    }
    redeeming = true;
    _notify();
    try {
      await _repository.redeemSubscriptionCode(trimmed);
      if (_disposed) return false;
      await authProvider.refreshUser();
      await loadStatus();
      if (_disposed) return false;
      final active = (authProvider.user?.subStatus ?? '') == 'active';
      if (active) {
        onMessage('تم تفعيل اشتراكك الشهري بنجاح! 🎉');
        return true;
      }
      onMessage('تعذّر التحقق من تفعيل الحساب، حاول التحديث', isError: true);
      return false;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        redeeming = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
