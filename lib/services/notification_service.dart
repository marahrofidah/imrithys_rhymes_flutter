import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  static const String channelId = 'imrithy_daily_channel';
  static const String channelName = 'Notifikasi Harian Imrithy';
  static const String channelDescription =
      'Pengingat harian dari guru atau pengingat sistem sebelum pergantian hari';
  static const int dailyReminderNotificationId = 888;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Inisialisasi timezone database
      tz.initializeTimeZones();

      // Default ke Asia/Jakarta jika platform tidak menyediakan nama timezone
      try {
        final location = tz.getLocation('Asia/Jakarta');
        tz.setLocalLocation(location);
      } catch (_) {
        // Fallback jika lokasi spesifik tidak ditemukan
      }

      // Android settings
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // Darwin / iOS settings
      const DarwinInitializationSettings darwinSettings =
          DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          );

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _notificationsPlugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint('Notification clicked: ${response.payload}');
        },
      );

      // Buat Android Notification Channel
      if (Platform.isAndroid) {
        final androidImplementation = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

        if (androidImplementation != null) {
          await androidImplementation.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: channelDescription,
              importance: Importance.high,
              playSound: true,
              enableVibration: true,
            ),
          );

          // Request permission untuk Android 13+
          await androidImplementation.requestNotificationsPermission();
        }
      }

      _isInitialized = true;
      debugPrint('NotificationService initialized successfully');
    } catch (e) {
      debugPrint('Error initializing NotificationService: $e');
    }
  }

  /// Menampilkan notifikasi langsung (instant)
  Future<void> showNotification({
    int id = 0,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      if (!_isInitialized) await initialize();

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            showWhen: true,
          );

      const DarwinNotificationDetails darwinDetails =
          DarwinNotificationDetails();

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _notificationsPlugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: platformDetails,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Error showing instant notification: $e');
    }
  }

  /// Menjadwalkan pengingat harian pada pukul 20:00 setiap hari
  Future<void> scheduleDaily20Reminder({String? title, String? body}) async {
    try {
      if (!_isInitialized) await initialize();

      final scheduledTime = _nextInstanceOf20PM();

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
          );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      );

      await _notificationsPlugin.zonedSchedule(
        id: dailyReminderNotificationId,
        scheduledDate: scheduledTime,
        notificationDetails: platformDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title ?? 'Pengingat Belajar Imrithy (20.00)',
        body:
            body ??
            'Pergantian hari segera tiba! Cek pesan gurumu atau selesaikan tikror malam ini agar streak tetap terjaga',
        matchDateTimeComponents: DateTimeComponents.time,
      );

      debugPrint('Daily 20:00 reminder scheduled at: $scheduledTime');
    } catch (e) {
      debugPrint('Error scheduling daily reminder: $e');
    }
  }

  /// Menghitung waktu pukul 20:00 terdekat
  tz.TZDateTime _nextInstanceOf20PM() {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      20,
      0,
      0,
    );

    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  /// Batalkan notifikasi terjadwal
  Future<void> cancelDailyReminder() async {
    try {
      await _notificationsPlugin.cancel(id: dailyReminderNotificationId);
    } catch (e) {
      debugPrint('Error canceling reminder: $e');
    }
  }
}
