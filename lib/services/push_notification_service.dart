import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import 'notification_service.dart';
import 'supabase_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  DartPluginRegistrant.ensureInitialized();
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  if (message.data['type'] == 'teacher_message') {
    await NotificationService().cancelDailyReminder();
  }
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService _instance = PushNotificationService._();
  factory PushNotificationService() => _instance;

  StreamSubscription<String>? _tokenSubscription;
  String? _registeredStudentId;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      FirebaseMessaging.onBackgroundMessage(
        firebaseMessagingBackgroundHandler,
      );
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      _initialized = true;
    } catch (error) {
      debugPrint('Push notification initialization error: $error');
    }
  }

  Future<void> registerStudentDevice(String studentId) async {
    try {
      if (!_initialized) await initialize();
      if (!_initialized || studentId.isEmpty) return;

      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      await _tokenSubscription?.cancel();
      _registeredStudentId = studentId;
      _tokenSubscription = messaging.onRegistered.listen((installationId) {
        final currentStudentId = _registeredStudentId;
        if (currentStudentId != null) {
          unawaited(_saveToken(currentStudentId, installationId));
        }
      });
      await messaging.register();
    } catch (error) {
      debugPrint('Push token registration error: $error');
    }
  }

  Future<void> _saveToken(String studentId, String token) async {
    try {
      await SupabaseService().saveStudentPushToken(
        studentId: studentId,
        token: token,
      );
    } catch (error) {
      debugPrint('Saving push token error: $error');
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (message.data['type'] == 'teacher_message') {
      await NotificationService().cancelDailyReminder();
    }

    final title = message.notification?.title ?? message.data['title'];
    final body = message.notification?.body ?? message.data['body'];
    if (title == null || body == null) return;

    await NotificationService().showNotification(
      id: (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) &
          0x7fffffff,
      title: title,
      body: body,
      payload: message.data['type'],
    );
  }
}
