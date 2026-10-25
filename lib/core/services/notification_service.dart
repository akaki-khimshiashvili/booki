// lib/core/services/notification_service.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../../l10n/generated/app_localizations.dart';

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
///
/// The one exception is the booking reminder ("Still coming?", an hour
/// before a confirmed booking -- see [scheduleBookingReminder]): that one
/// is handed to the OS ahead of time as a *scheduled* notification, so it
/// does fire with the app closed. Tapping it lands on the Bookings tab via
/// [bookingToOpen].
class NotificationService {
  NotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static int _nextId = 0;
  // Completes once initialize() has finished (successfully or not) --
  // initialize() is fire-and-forget at app start, so reminder scheduling
  // waits on this rather than racing the plugin's own setup.
  static final _ready = Completer<void>();

  static const _reminderPayloadPrefix = 'booking-reminder:';

  /// Set to a booking id when the user taps its reminder notification --
  /// whether the app was running or was launched by that tap. AppShell
  /// listens to switch to the Bookings tab, and the Bookings tab to
  /// highlight that booking, which then clears it back to null.
  static final bookingToOpen = ValueNotifier<String?>(null);

  // English until [localizeChannels] runs with the app's language.
  static AndroidNotificationChannel _reminderChannel =
      const AndroidNotificationChannel(
        'booking_reminders',
        'Booking reminders',
        description: 'An hour before a booking, asks if you are still coming',
        importance: Importance.high,
      );

  static AndroidNotificationChannel _bookingChannel =
      const AndroidNotificationChannel(
        'booking_outcomes',
        'Booking updates',
        description: 'When a booking request is confirmed or declined',
        importance: Importance.high,
      );

  /// Names the two Android channels (listed in the system's notification
  /// settings for this app) in the app's language. Same ids, so Android
  /// renames the existing channels in place. The names are swapped
  /// synchronously, so a notification shown right after already uses them.
  static Future<void> localizeChannels(AppLocalizations l10n) async {
    if (_reminderChannel.name == l10n.notifRemindersChannelName) return;
    _reminderChannel = AndroidNotificationChannel(
      _reminderChannel.id,
      l10n.notifRemindersChannelName,
      description: l10n.notifRemindersChannelDescription,
      importance: Importance.high,
    );
    _bookingChannel = AndroidNotificationChannel(
      _bookingChannel.id,
      l10n.notifUpdatesChannelName,
      description: l10n.notifUpdatesChannelDescription,
      importance: Importance.high,
    );
    if (!_initialized) return;
    await _ready.future;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(_bookingChannel);
      await android?.createNotificationChannel(_reminderChannel);
    } catch (e) {
      if (kDebugMode) debugPrint('localizeChannels failed: $e');
    }
  }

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
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
        onDidReceiveNotificationResponse: (response) =>
            _handleTapPayload(response.payload),
      );

      // Cold start from a reminder tap: the tap callback above only fires
      // for a running app, so the launch itself has to be asked about.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _handleTapPayload(launch!.notificationResponse?.payload);
      }

      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_bookingChannel);
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_reminderChannel);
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
    } finally {
      _ready.complete();
    }
  }

  /// Shows one OS notification with [title]/[body]. Each call gets a fresh
  /// id so consecutive notifications (e.g. two bookings resolved close
  /// together) stack instead of one overwriting the other.
  static Future<void> show({
    required String title,
    required String body,
  }) async {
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

  static void _handleTapPayload(String? payload) {
    if (payload == null || !payload.startsWith(_reminderPayloadPrefix)) return;
    bookingToOpen.value = payload.substring(_reminderPayloadPrefix.length);
  }

  /// Stable per-booking notification id, so rescheduling replaces rather
  /// than duplicates, and kept in a range [show]'s small counter ids never
  /// reach.
  static int _reminderId(String bookingId) =>
      0x10000000 +
      int.parse(bookingId.replaceAll('-', '').substring(0, 7), radix: 16);

  /// Schedules (or re-schedules) the "Still coming?" reminder for one
  /// booking at [at], a real instant. Inexact on Android (no exact-alarm
  /// permission needed), so it can land a few minutes late -- fine for a
  /// one-hour heads-up.
  static Future<void> scheduleBookingReminder({
    required String bookingId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    if (!_initialized) return;
    await _ready.future;
    try {
      await _plugin.zonedSchedule(
        id: _reminderId(bookingId),
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        title: title,
        body: body,
        payload: '$_reminderPayloadPrefix$bookingId',
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _reminderChannel.id,
            _reminderChannel.name,
            channelDescription: _reminderChannel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('scheduleBookingReminder failed: $e');
    }
  }

  /// Booking ids that currently have a reminder waiting to fire.
  static Future<Set<String>> scheduledReminderBookingIds() async {
    if (!_initialized) return {};
    await _ready.future;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      return {
        for (final r in pending)
          if (r.payload?.startsWith(_reminderPayloadPrefix) ?? false)
            r.payload!.substring(_reminderPayloadPrefix.length),
      };
    } catch (e) {
      if (kDebugMode) debugPrint('scheduledReminderBookingIds failed: $e');
      return {};
    }
  }

  static Future<void> cancelBookingReminder(String bookingId) async {
    if (!_initialized) return;
    await _ready.future;
    try {
      await _plugin.cancel(id: _reminderId(bookingId));
    } catch (e) {
      if (kDebugMode) debugPrint('cancelBookingReminder failed: $e');
    }
  }

  /// Every waiting booking reminder -- on sign-out or account deletion, so
  /// one diner's "Still coming?" (venue, seat, time) doesn't pop up on the
  /// device after they've left it.
  static Future<void> cancelAllBookingReminders() async {
    for (final bookingId in await scheduledReminderBookingIds()) {
      await cancelBookingReminder(bookingId);
    }
  }
}
