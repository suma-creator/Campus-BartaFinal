import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_client.dart';
import 'auth_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Android displays FCM notification payloads while the app is backgrounded.
}

class PushNotificationService {
  PushNotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'campus_barta_updates_v2',
    'Campus Barta updates',
    description: 'Academic notices and class announcements',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<RemoteMessage>? _messageSubscription;
  static StreamSubscription<RemoteMessage>? _openedSubscription;
  static bool _initialized = false;

  /// The app supplies navigation so this service stays independent of screens.
  static void Function(Map<String, dynamic> data)? onNotificationTap;

  static Future<void> initialize() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    const androidSettings = AndroidInitializationSettings('ic_launcher');
    await _local.initialize(
      settings: const InitializationSettings(android: androidSettings),
      onDidReceiveNotificationResponse: (response) {
        final raw = response.payload;
        if (raw == null || raw.isEmpty) return;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            onNotificationTap?.call(Map<String, dynamic>.from(decoded));
          }
        } catch (error) {
          debugPrint('Could not read local notification payload: $error');
        }
      },
    );
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    await FirebaseMessaging.instance.setAutoInitEnabled(true);

    _messageSubscription ??= FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      debugPrint('[FCM] Foreground message received: id=${message.messageId}, hasNotification=${notification != null}, data=${message.data}');
      final title = notification?.title ?? message.data['title']?.toString();
      final body = notification?.body ?? message.data['body']?.toString();
      if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
        debugPrint('[FCM] Foreground message has no displayable title/body.');
        return;
      }
      final payload = jsonEncode(message.data);
      try {
        await _local.show(
          id: message.messageId.hashCode,
          title: title ?? 'Campus Barta',
          body: body ?? 'You have a new update.',
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channel.id,
              _channel.name,
              channelDescription: _channel.description,
              importance: Importance.high,
              priority: Priority.high,
              playSound: true,
              enableVibration: true,
              // flutter_local_notifications expects a resource name, not
              // an Android resource reference such as @mipmap/ic_launcher.
              icon: 'ic_launcher',
            ),
          ),
          payload: payload,
        );
        debugPrint('[FCM] Foreground notification displayed.');
      } catch (error, stack) {
        debugPrint('[FCM] Could not display foreground notification: $error');
        debugPrintStack(stackTrace: stack);
      }
    });

    _openedSubscription ??=
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
      onNotificationTap?.call(Map<String, dynamic>.from(message.data));
    });

    _tokenSubscription ??=
        FirebaseMessaging.instance.onTokenRefresh.listen(_registerToken);
    _initialized = true;
  }

  /// Handles an FCM notification that launched the app from a terminated state.
  static Future<void> handleInitialMessage() async {
    if (!_initialized) return;
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) {
        onNotificationTap?.call(Map<String, dynamic>.from(message.data));
      }
    } catch (error) {
      debugPrint('Could not read initial FCM notification: $error');
    }
  }

  static Future<void> requestPermissionAndRegister() async {
    // Do not register an FCM token before a user session exists.
    if (await AuthService.token() == null) return;

    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint('[FCM] Notification permission: ${settings.authorizationStatus}.');
    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _registerToken(token);
      } else {
        debugPrint('[FCM] Firebase returned an empty registration token.');
      }
    } else {
      debugPrint('[FCM] Permission not granted; device token was not registered.');
    }
  }

  /// Registers the current token on app startup only when the user has
  /// already granted notification permission. This avoids showing a
  /// permission prompt every time the app is opened.
  static Future<void> registerIfPermissionGranted() async {
    if (await AuthService.token() == null) return;

    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _registerToken(token);
      }
    } catch (error) {
      debugPrint('Could not register existing push permission: $error');
    }
  }

  static Future<void> _registerToken(String token) async {
    // Token refresh can fire while signed out; wait for the next login event.
    if (await AuthService.token() == null) return;

    try {
      await ApiClient.post(
        '/push-tokens',
        body: {'token': token, 'platform': defaultTargetPlatform.name},
      );
      debugPrint('[FCM] Device token registered with Campus Barta API.');
    } catch (error) {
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
    await _openedSubscription?.cancel();
    _initialized = false;
  }
}
