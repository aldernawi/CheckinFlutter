import 'package:checkin_flutter/core/notifications/reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Sunday 3 January 2027, 07:00 in Libya.
  final sundayMorning = DateTime(2027, 1, 3, 7);

  List<PlannedReminder> plan({
    DateTime? now,
    bool todayIsWorkDay = true,
    bool checkedIn = false,
    bool checkedOut = false,
    Map<int, bool> knownWorkDays = const {},
  }) => planReminders(
    now: now ?? sundayMorning,
    shiftStart: '09:00:00',
    shiftEnd: '15:00:00',
    todayIsWorkDay: todayIsWorkDay,
    checkedIn: checkedIn,
    checkedOut: checkedOut,
    knownWorkDays: knownWorkDays,
  );

  test('check-in reminder 10 minutes before the shift, check-out at its end', () {
    final today = plan().where((r) => r.at.day == 3).toList();

    expect(today, hasLength(2));
    expect(today[0].kind, ReminderKind.checkIn);
    expect(today[0].at, DateTime(2027, 1, 3, 8, 50));
    expect(today[0].body, contains('10 دقائق'));
    expect(today[0].body, contains('09:00'));
    expect(today[1].kind, ReminderKind.checkOut);
    expect(today[1].at, DateTime(2027, 1, 3, 15));
  });

  test('Friday and Saturday get no reminders by default', () {
    final days = plan().map((r) => r.at.weekday).toSet();

    expect(days, isNot(contains(DateTime.friday)));
    expect(days, isNot(contains(DateTime.saturday)));
    expect(days, containsAll(defaultWorkDays));
  });

  test('a learned work week replaces the default', () {
    final days = plan(
      knownWorkDays: {DateTime.saturday: true, DateTime.thursday: false},
    ).map((r) => r.at.weekday).toSet();

    expect(days, contains(DateTime.saturday));
    expect(days, isNot(contains(DateTime.thursday)));
  });

  test('a holiday today gets no reminders today', () {
    final today = plan(todayIsWorkDay: false).where((r) => r.at.day == 3);

    expect(today, isEmpty);
  });

  test('after checking in only the check-out reminder is left today', () {
    final today = plan(checkedIn: true).where((r) => r.at.day == 3).toList();

    expect(today.map((r) => r.kind), [ReminderKind.checkOut]);
  });

  test('times already passed are not scheduled', () {
    final today = plan(
      now: DateTime(2027, 1, 3, 10),
    ).where((r) => r.at.day == 3).toList();

    expect(today.map((r) => r.kind), [ReminderKind.checkOut]);
  });

  test('every reminder has its own id', () {
    final ids = plan().map((r) => r.id).toList();

    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.every((id) => id >= 100 && id < 100 + reminderDaysAhead * 2), isTrue);
  });

  test('a night shift ends on the next day', () {
    final reminders = planReminders(
      now: sundayMorning,
      shiftStart: '22:00',
      shiftEnd: '06:00',
      todayIsWorkDay: true,
      checkedIn: false,
      checkedOut: false,
    );
    final checkOut = reminders.firstWhere(
      (r) => r.kind == ReminderKind.checkOut,
    );

    expect(checkOut.at, DateTime(2027, 1, 4, 6));
  });

  test('unreadable shift times schedule nothing', () {
    expect(
      planReminders(
        now: sundayMorning,
        shiftStart: '',
        shiftEnd: '15:00',
        todayIsWorkDay: true,
        checkedIn: false,
        checkedOut: false,
      ),
      isEmpty,
    );
  });
}
