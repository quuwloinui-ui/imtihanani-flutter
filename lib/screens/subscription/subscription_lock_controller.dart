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

  bool refreshing = false;
  List<Map<String, dynamic>> requests = [];
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadStatus() async {
    try {
      final res = await _repository.subscriptionStatus();
      if (_disposed) return;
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
    await authProvider.refreshUser();
    await loadStatus();
    if (_disposed) return;
    refreshing = false;
    _notify();
    final active = authProvider.user?.isSubscriptionActive ?? false;
    onMessage(
      active
          ? 'تم تفعيل اشتراكك الشهري بنجاح! 🎉'
          : 'لا يزال الاشتراك بانتظار التفعيل',
      isError: !active,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
