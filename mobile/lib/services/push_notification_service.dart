import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Notification payloads are displayed by Android while the app is in background.
  // Keep this handler top-level so Flutter can invoke it in a background isolate.
}

class PushNotificationService {
  PushNotificationService._();

  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<RemoteMessage>? _messageSubscription;

  static Future<void> initialize() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await FirebaseMessaging.instance.setAutoInitEnabled(true);

    _messageSubscription ??= FirebaseMessaging.onMessage.listen((message) {
      // Foreground message handling is intentionally kept separate from the
      // in-app notification feed; a local notification UI will be added next.
      debugPrint('FCM foreground message received: ${message.messageId}');
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('FCM notification opened: ${message.messageId}');
    });

    _tokenSubscription ??=
        FirebaseMessaging.instance.onTokenRefresh.listen(_registerToken);
  }

  static Future<void> requestPermissionAndRegister() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _registerToken(token);
      }
    }
  }

  static Future<void> _registerToken(String token) async {
    try {
      await ApiClient.post(
        '/push-tokens',
        body: {'token': token, 'platform': defaultTargetPlatform.name},
      );
    } catch (error) {
      // Token refresh can happen before login or while offline. A later
      // authenticated registration will retry.
      debugPrint('FCM token registration deferred: $error');
    }
  }

  static Future<void> unregisterCurrentToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) return;
    try {
      await ApiClient.delete('/push-tokens', body: {'token': token});
    } catch (error) {
      debugPrint('FCM token removal failed: $error');
    }
  }

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _messageSubscription?.cancel();
  }
}
