/// Works out when the check-in and check-out reminders should fire.
///
/// Kept free of plugins so the rules can be tested directly.
library;

enum ReminderKind { checkIn, checkOut }

class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final ReminderKind kind;

  /// Wall-clock time in Libya (the time zone the shift times are set in).
  final DateTime at;
  final String title;
  final String body;
}

/// How many minutes before the shift the check-in reminder fires.
const checkInReminderLead = Duration(minutes: 10);

/// How many days ahead reminders are scheduled. They are rescheduled every
/// time the app loads the attendance status.
const reminderDaysAhead = 7;

/// Libya's usual work week, used for days the app has not yet seen:
/// Sunday to Thursday.
const defaultWorkDays = {
  DateTime.sunday,
  DateTime.monday,
  DateTime.tuesday,
  DateTime.wednesday,
  DateTime.thursday,
};

/// Parses "09:00" or "09:00:00" into minutes after midnight.
int? parseShiftTime(String value) {
  final parts = value.trim().split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return hour * 60 + minute;
}

String formatClock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Plans the reminders for today and the following days.
///
/// [now] is the current wall-clock time in Libya. For today the server's
/// answer is used ([todayIsWorkDay], [checkedIn], [checkedOut]); for later
/// days, [knownWorkDays] holds what the app learned on earlier days, and
/// [defaultWorkDays] fills the rest.
List<PlannedReminder> planReminders({
  required DateTime now,
  required String shiftStart,
  required String shiftEnd,
  required bool todayIsWorkDay,
  required bool checkedIn,
  required bool checkedOut,
  Map<int, bool> knownWorkDays = const {},
}) {
  final start = parseShiftTime(shiftStart);
  final end = parseShiftTime(shiftEnd);
  if (start == null || end == null) return const [];

  final today = DateTime(now.year, now.month, now.day);
  final reminders = <PlannedReminder>[];

  for (var offset = 0; offset < reminderDaysAhead; offset++) {
    final day = DateTime(today.year, today.month, today.day + offset);
    final isToday = offset == 0;
    final isWorkDay = isToday
        ? todayIsWorkDay
        : knownWorkDays[day.weekday] ?? defaultWorkDays.contains(day.weekday);
    if (!isWorkDay) continue;

    final checkInAt = day
        .add(Duration(minutes: start))
        .subtract(checkInReminderLead);
    if (checkInAt.isAfter(now) && !(isToday && checkedIn)) {
      reminders.add(
        PlannedReminder(
          id: 100 + offset * 2,
          kind: ReminderKind.checkIn,
          at: checkInAt,
          title: 'تذكير بتسجيل الحضور',
          body:
              'متبقٍ ${checkInReminderLead.inMinutes} دقائق على بداية الدوام '
              '(${formatClock(start)}). افتح التطبيق وسجّل حضورك.',
        ),
      );
    }

    // A shift that ends after midnight ends on the next day.
    final endDay = end <= start ? day.add(const Duration(days: 1)) : day;
    final checkOutAt = endDay.add(Duration(minutes: end));
    if (checkOutAt.isAfter(now) && !(isToday && checkedOut)) {
      reminders.add(
        PlannedReminder(
          id: 101 + offset * 2,
          kind: ReminderKind.checkOut,
          at: checkOutAt,
          title: 'حان وقت الانصراف',
          body:
              'انتهى الدوام (${formatClock(end)}). لا تنسَ تسجيل الانصراف.',
        ),
      );
    }
  }
  return reminders;
}
