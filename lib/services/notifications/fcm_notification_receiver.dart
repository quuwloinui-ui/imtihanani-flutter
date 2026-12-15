import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

/// Owns FCM stream subscriptions; message interpretation stays outside this class.
class FcmNotificationReceiver {
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenSubscription;

  Future<void> start({
    required void Function(RemoteMessage message) onForegroundMessage,
    required void Function(RemoteMessage message) onMessageOpened,
    required void Function(String token) onTokenRefresh,
  }) async {
    await stop();
    _foregroundSubscription =
        FirebaseMessaging.onMessage.listen(onForegroundMessage);
    _openedSubscription =
        FirebaseMessaging.onMessageOpenedApp.listen(onMessageOpened);
    _tokenSubscription =
        FirebaseMessaging.instance.onTokenRefresh.listen(onTokenRefresh);
  }

  Future<void> stop() async {
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _tokenSubscription?.cancel();
    _foregroundSubscription = null;
    _openedSubscription = null;
    _tokenSubscription = null;
  }
}
