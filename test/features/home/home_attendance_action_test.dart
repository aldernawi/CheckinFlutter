import 'package:checkin_flutter/core/services/device_identity_service.dart';
import 'package:checkin_flutter/core/services/location_service.dart';
import 'package:checkin_flutter/features/attendance/attendance_repository.dart';
import 'package:checkin_flutter/features/home/home_provider.dart';
import 'package:checkin_flutter/offline/queue/offline_queue_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

class _FailingLocation extends LocationService {
  @override
  Future<Position> getCurrentLocation({
    Duration timeLimit = const Duration(seconds: 20),
  }) async => throw Exception(LocationService.unavailableMessage);
}

class _FixedLocation extends LocationService {
  @override
  Future<Position> getCurrentLocation({
    Duration timeLimit = const Duration(seconds: 20),
  }) async => Position(
    latitude: 32.9,
    longitude: 13.2,
    timestamp: DateTime.now(),
    accuracy: 10,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

class _Device implements DeviceIdentityService {
  @override
  Future<DeviceIdentity> getIdentity() async =>
      DeviceIdentity(id: 'device-1', name: 'Test', type: 'Android');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Simulates an unexpected failure (for example a parsing error) while the
/// server is being asked for nearby work locations.
class _ThrowingAttendance implements AttendanceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(Exception('خطأ غير متوقع'));
}

class _UnusedQueue implements OfflineQueueRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a GPS failure stops the spinner and explains why', () async {
    final notifier = HomeNotifier(
      _ThrowingAttendance(),
      _UnusedQueue(),
      _FailingLocation(),
      _Device(),
    );
    addTearDown(notifier.dispose);

    await notifier.attendanceAction();

    expect(notifier.state.isActionLoading, isFalse);
    expect(notifier.state.isLocationLoading, isFalse);
    expect(notifier.state.errorMessage, LocationService.unavailableMessage);
    expect(notifier.state.locationStatus, LocationService.unavailableMessage);
  });

  test('an unexpected server error stops the spinner', () async {
    final notifier = HomeNotifier(
      _ThrowingAttendance(),
      _UnusedQueue(),
      _FixedLocation(),
      _Device(),
    );
    addTearDown(notifier.dispose);

    await notifier.attendanceAction();

    expect(notifier.state.isActionLoading, isFalse);
    expect(notifier.state.errorMessage, 'خطأ غير متوقع');
  });
}
