import 'dart:convert';

import 'package:checkin_flutter/core/logging/app_logger.dart';
import 'package:checkin_flutter/core/models/attendance_models.dart';
import 'package:checkin_flutter/core/notifications/reminder_plan.dart';
import 'package:checkin_flutter/core/storage/secure_storage_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules check-in and check-out reminders on this device.
///
/// The reminders are local notifications: the phone shows them at the set
/// time even if the app is closed or the employee has been signed out, so
/// no push server is needed. They are rescheduled whenever the app loads
/// the attendance status.
class AttendanceReminderService {
  AttendanceReminderService(this._storage, [FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Shift times are set in Libya time on the server.
  static const timeZoneName = 'Africa/Tripoli';
  static const _workDaysKey = 'known_work_days';
  static const _firstId = 100;
  static const _lastId = 100 + reminderDaysAhead * 2;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'attendance_reminders',
      'تذكيرات الحضور والانصراف',
      channelDescription: 'تذكير قبل بداية الدوام وعند وقت الانصراف',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentSound: true,
    ),
  );

  final SecureStorageService _storage;
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _permissionAsked = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  /// Asks once per app run for permission to show notifications.
  Future<void> requestPermission() async {
    if (_permissionAsked) return;
    _permissionAsked = true;
    try {
      await _ensureInitialized();
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (error, stack) {
      AppLogger.instance.error('Notification permission failed', error, stack);
    }
  }

  /// Replaces the scheduled reminders using today's attendance status.
  Future<void> syncWith(AttendanceStatusResponse status) async {
    final shift = status.shift;
    try {
      await _ensureInitialized();
      final location = tz.getLocation(timeZoneName);
      final now = tz.TZDateTime.now(location);
      final knownWorkDays = await _rememberWorkDay(
        now.weekday,
        status.isWorkDay,
      );

      await cancelAll();
      if (shift == null) return;

      final plan = planReminders(
        now: DateTime(now.year, now.month, now.day, now.hour, now.minute),
        shiftStart: shift.startTime,
        shiftEnd: shift.endTime,
        todayIsWorkDay: status.isWorkDay,
        checkedIn: status.isCheckedIn,
        checkedOut: status.isCheckedOut,
        knownWorkDays: knownWorkDays,
      );
      final mode = await _scheduleMode();
      for (final reminder in plan) {
        await _plugin.zonedSchedule(
          reminder.id,
          reminder.title,
          reminder.body,
          tz.TZDateTime(
            location,
            reminder.at.year,
            reminder.at.month,
            reminder.at.day,
            reminder.at.hour,
            reminder.at.minute,
          ),
          _details,
          androidScheduleMode: mode,
        );
      }
    } catch (error, stack) {
      AppLogger.instance.error('Scheduling reminders failed', error, stack);
    }
  }

  /// Removes every attendance reminder, for example when the employee signs
  /// out so the next person on this phone does not get them.
  Future<void> cancelAll() async {
    try {
      await _ensureInitialized();
      for (var id = _firstId; id < _lastId; id++) {
        await _plugin.cancel(id);
      }
    } catch (error, stack) {
      AppLogger.instance.error('Cancelling reminders failed', error, stack);
    }
  }

  /// Exact timing where Android allows it, otherwise the system may delay
  /// the reminder by a few minutes to save battery.
  Future<AndroidScheduleMode> _scheduleMode() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Remembers whether this weekday was a work day, so later weeks follow
  /// the employee's real schedule rather than the default work week.
  Future<Map<int, bool>> _rememberWorkDay(int weekday, bool isWorkDay) async {
    final known = <int, bool>{};
    try {
      final raw = await _storage.read(_workDaysKey);
      if (raw != null) {
        (jsonDecode(raw) as Map<String, dynamic>).forEach(
          (key, value) => known[int.parse(key)] = value == true,
        );
      }
    } catch (_) {
      known.clear();
    }
    // A holiday also reads as "not a work day"; only learn positive days
    // and keep a learned work day from being switched off by one holiday.
    if (isWorkDay || !known.containsKey(weekday)) known[weekday] = isWorkDay;
    await _storage.write(
      _workDaysKey,
      jsonEncode(known.map((key, value) => MapEntry('$key', value))),
    );
    return known;
  }
}

final attendanceReminderServiceProvider = Provider<AttendanceReminderService>(
  (ref) => AttendanceReminderService(ref.watch(secureStorageServiceProvider)),
);
