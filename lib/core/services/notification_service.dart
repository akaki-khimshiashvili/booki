// lib/core/services/notification_service.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Thin wrapper around flutter_local_notifications -- shows a genuine OS
/// notification (appears in the system tray / lock screen, not just an
/// in-app banner) the moment something worth surfacing happens while the
/// app is running (see BookingOutcomeListener, which calls [show] whenever
/// a booking's status changes).
///
/// Deliberately *local* only: this fires from inside the running app the
/// moment a Supabase Realtime update arrives, so it works whenever the app
/// is open (foreground) or recently backgrounded, but it can't wake the
/// app up from being fully closed/killed the way a real push notification
/// would -- that needs a server that can reach the device on its own
/// (Firebase Cloud Messaging, most commonly), which in turn needs its own
/// Firebase project and credentials this app doesn't have set up yet.
/// This is the "for now" version of that.
class NotificationService {
  NotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static int _nextId = 0;

  static const AndroidNotificationChannel _bookingChannel =
      AndroidNotificationChannel(
        'booking_outcomes',
        'Booking updates',
        description: 'When a booking request is confirmed or declined',
        importance: Importance.high,
      );

  /// Sets up the plugin and asks for OS-level notification permission.
  /// Safe to call once at app start (see main.dart) -- a second call is a
  /// no-op. Permission prompts can fail on platforms without a real
  /// notification center (e.g. running tests); that's swallowed rather
  /// than crashing app start over a non-essential feature.
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const iosSettings = IOSInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
      );

      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_bookingChannel);
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService.initialize failed: $e');
      }
    }
  }

  /// Shows one OS notification with [title]/[body]. Each call gets a fresh
  /// id so consecutive notifications (e.g. two bookings resolved close
  /// together) stack instead of one overwriting the other.
  static Future<void> show({required String title, required String body}) async {
    if (!_initialized) return;
    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _bookingChannel.id,
            _bookingChannel.name,
            channelDescription: _bookingChannel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('NotificationService.show failed: $e');
    }
  }
}
