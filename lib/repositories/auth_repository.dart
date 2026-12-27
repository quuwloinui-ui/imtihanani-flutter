import 'package:flutter/foundation.dart';
import '../core/network/api_client.dart';
import 'base_repository.dart';

class AuthRepository extends BaseRepository {
  AuthRepository([super.gateway]);
  static final AuthRepository instance = AuthRepository();

  /// تهيئة الجلسة (الكوكيز) مرة واحدة.
  Future<void> initSession() => ApiClient.instance.init();
  Future<void> clearSession() => ApiClient.instance.clearCookies();
  set onUnauthorized(VoidCallback? cb) =>
      ApiClient.instance.onUnauthorized = cb;

  Future<Map<String, dynamic>> boot() => api.get('boot');
  Future<Map<String, dynamic>> login(Map<String, dynamic> body) =>
      api.post('login', body);
  Future<Map<String, dynamic>> loginWithGoogle(Map<String, dynamic> body) =>
      api.post('login/google', body);
  Future<Map<String, dynamic>> loginAsGuest(Map<String, dynamic> body) =>
      api.post('login/guest', body);
  Future<Map<String, dynamic>> logout() => api.post('logout');
  Future<Map<String, dynamic>> deleteAccount() => api.post('account/delete');
  Future<Map<String, dynamic>> wipeAccount(Map<String, dynamic> body) =>
      api.post('wipe', body);

  Future<Map<String, dynamic>> updateProvince(String prov) =>
      api.post('profile/prov', {'prov': prov});
  Future<Map<String, dynamic>> updateProfile(
          {required String name,
          required String prov,
          String avatar = '',
          String? sph,
          String? pph}) =>
      api.post('profile/update', {
        'name': name,
        'prov': prov,
        'avatar': avatar,
        if (sph != null) 'sph': sph,
        if (pph != null) 'pph': pph
      });
  Future<Map<String, dynamic>> resolveRenewal(String ref) =>
      api.post('subscription/resolve', {'ref': ref});
  Future<Map<String, dynamic>> subscriptionStatus() =>
      api.get('subscription/status');
  Future<Map<String, dynamic>> requestSubscription(Map<String, dynamic> body) =>
      api.post('subscription/request', body);
  Future<Map<String, dynamic>> subscriptionRequests() =>
      api.get('subscription/requests');
  Future<Map<String, dynamic>> activateSubscription(
          Map<String, dynamic> body) =>
      api.post('subscription/activate', body);
  Future<Map<String, dynamic>> generateSubscriptionCode(
          Map<String, dynamic> body) =>
      api.post('subscription/generate-code', body);
  Future<Map<String, dynamic>> redeemSubscriptionCode(String code) =>
      api.post('subscription/redeem', {'code': code});
  Future<Map<String, dynamic>> rejectSubscriptionRequest(
          Map<String, dynamic> body) =>
      api.post('subscription/reject', body);
}
