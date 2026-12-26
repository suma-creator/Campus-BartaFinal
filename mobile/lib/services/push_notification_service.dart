import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_client.dart';
import 'auth_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Notification payloads are displayed by Android when the app is backgrounded.
}

class PushNotificationService {
  PushNotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'campus_barta_updates_v3',
    'Campus Barta updates',
    description: 'Academic notices and class announcements',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<RemoteMessage>? _messageSubscription;
  static StreamSubscription<RemoteMessage>? _openedSubscription;
  static bool _initialized = false;
  static bool _localReady = false;

  static void Function(Map<String, dynamic> data)? onNotificationTap;

  static Future<void> initialize() async {
    if (_initialized) return;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await FirebaseMessaging.instance.setAutoInitEnabled(true);

    // Subscribe to FCM before initializing the optional local-notification
    // plugin. A local plugin/channel failure must not disable FCM listeners.
    _messageSubscription ??= FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      final title = notification?.title ?? message.data['title']?.toString();
      final body = notification?.body ?? message.data['body']?.toString();
      debugPrint('[FCM] Foreground message: id=${message.messageId}, titlePresent=${title?.isNotEmpty == true}, bodyPresent=${body?.isNotEmpty == true}');
      if (!_localReady || ((title == null || title.isEmpty) &&
          (body == null || body.isEmpty))) {
        debugPrint('[FCM] Foreground display skipped: localReady=$_localReady');
        return;
      }
      try {
        await _local.show(
          id: message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
          title: title ?? 'Campus Barta',
          body: body ?? 'You have a new update.',
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channel.id,
              _channel.name,
              channelDescription: _channel.description,
              importance: Importance.max,
              priority: Priority.max,
              playSound: true,
              enableVibration: true,
              icon: 'ic_stat_notification',
            ),
          ),
          payload: jsonEncode(message.data),
        );
        debugPrint('[FCM] Foreground local notification displayed.');
      } catch (error, stack) {
        debugPrint('[FCM] Foreground local notification failed: $error');
        debugPrintStack(stackTrace: stack);
      }
    });

    _openedSubscription ??= FirebaseMessaging.onMessageOpenedApp.listen((message) {
      onNotificationTap?.call(Map<String, dynamic>.from(message.data));
    });
    _tokenSubscription ??=
        FirebaseMessaging.instance.onTokenRefresh.listen(_registerToken);
    _initialized = true;

    try {
      const androidSettings = AndroidInitializationSettings('ic_stat_notification');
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
            debugPrint('[FCM] Could not read local notification payload: $error');
          }
        },
      );
      final android = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_channel);
      _localReady = true;
      debugPrint('[FCM] Local notification channel initialized: ${_channel.id}');
    } catch (error, stack) {
      _localReady = false;
      debugPrint('[FCM] Local notification setup failed: $error');
      debugPrintStack(stackTrace: stack);
    }
  }

  static Future<void> handleInitialMessage() async {
    if (!_initialized) return;
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) {
        onNotificationTap?.call(Map<String, dynamic>.from(message.data));
      }
    } catch (error) {
      debugPrint('[FCM] Could not read initial message: $error');
    }
  }

  static Future<void> requestPermissionAndRegister() async {
    if (await AuthService.token() == null) {
      debugPrint('[FCM] Skip permission/token registration: no app session.');
      return;
    }

    try {
      final android = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final localPermission = await android?.requestNotificationsPermission();
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      debugPrint('[FCM] Permission: firebase=${settings.authorizationStatus}, androidLocal=$localPermission');

      final current = await FirebaseMessaging.instance.getNotificationSettings();
      final allowed = current.authorizationStatus == AuthorizationStatus.authorized ||
          current.authorizationStatus == AuthorizationStatus.provisional;
      if (!allowed) {
        debugPrint('[FCM] Notifications are blocked by OS/user settings.');
        return;
      }
      await _registerCurrentToken();
    } catch (error, stack) {
      debugPrint('[FCM] Permission/token registration failed: $error');
      debugPrintStack(stackTrace: stack);
    }
  }

  static Future<void> registerIfPermissionGranted() async {
    if (await AuthService.token() == null) return;
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        await _registerCurrentToken();
      }
    } catch (error) {
      debugPrint('[FCM] Existing permission/token check failed: $error');
    }
  }

  static Future<void> _registerCurrentToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) {
      debugPrint('[FCM] Firebase returned an empty device token.');
      return;
    }
    await _registerToken(token);
  }

  static Future<void> _registerToken(String token) async {
    if (await AuthService.token() == null) return;
    try {
      await ApiClient.post(
        '/push-tokens',
        body: {'token': token, 'platform': defaultTargetPlatform.name},
      );
      debugPrint('[FCM] Device token successfully registered with API.');
    } catch (error) {
      debugPrint('[FCM] Device token registration failed/deferred: $error');
    }
  }

  static Future<void> unregisterCurrentToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) return;
    try {
      await ApiClient.delete('/push-tokens', body: {'token': token});
    } catch (error) {
      debugPrint('[FCM] Device token removal failed: $error');
    }
  }

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _messageSubscription?.cancel();
    await _openedSubscription?.cancel();
    _initialized = false;
    _localReady = false;
  }
}
