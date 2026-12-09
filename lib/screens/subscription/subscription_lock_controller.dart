import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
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

  String method = 'telegram';
  bool submitting = false;
  bool refreshing = false;
  List<Map<String, dynamic>> requests = [];
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void setMethod(String value) {
    method = value;
    _notify();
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

  Future<bool> submitRequest({
    required String fullName,
    required String cardPin,
    required String cardLast4,
    required String receiptNote,
  }) async {
    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      onMessage('يرجى إدخال الاسم الثلاثي', isError: true);
      return false;
    }
    if (method == 'asiacell' && cardPin.trim().length < 8) {
      onMessage('أدخل رقم كارت آسيا سيل بشكل صحيح', isError: true);
      return false;
    }
    if (method == 'mastercard' &&
        cardLast4.trim().length < 4 &&
        receiptNote.trim().isEmpty) {
      onMessage('أدخل رقم التحويل أو آخر 4 أرقام من البطاقة', isError: true);
      return false;
    }

    submitting = true;
    _notify();
    try {
      await _repository.requestSubscription({
        'method': method,
        'fullName': trimmedName,
        if (method == 'asiacell') 'cardPin': cardPin.trim(),
        if (method == 'mastercard') 'cardLast4': cardLast4.trim(),
        if (receiptNote.trim().isNotEmpty) 'receiptNote': receiptNote.trim(),
      });
      if (_disposed) return false;
      await loadStatus();
      if (_disposed) return false;
      onMessage('تم إرسال طلب التفعيل بنجاح! سيتم فتح حسابك فور التحقق.');
      if (method == 'telegram') {
        final code = authProvider.user?.code ?? '';
        final msg = Uri.encodeComponent(
            'مرحباً أريد تفعيل اشتراكي الشهري في منصة امتحاناني\nالاسم الثلاثي: $trimmedName\nالكود: $code');
        await launchUrl(
          Uri.parse(
              'https://t.me/${AppConstants.adminTelegramHandle}?text=$msg'),
          mode: LaunchMode.externalApplication,
        );
      }
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        submitting = false;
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
