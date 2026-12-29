import 'package:checkin_flutter/core/models/attendance_models.dart';
import 'package:checkin_flutter/core/network/api_response.dart';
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

/// Returns one work site at [distance] metres with a 100 m radius.
class _SiteAt implements AttendanceRepository {
  _SiteAt(this.distance);

  final double distance;
  double? requestedRadiusKm;

  @override
  Future<ApiResponse<NearbyLocationsResponse>> getNearbyLocations(
    double lat,
    double lng, {
    double? radiusKm,
  }) async {
    requestedRadiusKm = radiusKm;
    return ApiResponse(
      success: true,
      data: NearbyLocationsResponse(
        items: [
          NearbyLocationDto(
            id: 'site-1',
            name: 'Head office',
            nameAr: 'المقر الرئيسي',
            type: 0,
            latitude: 32.9,
            longitude: 13.2,
            radiusInMeters: 100,
            distanceInMeters: distance,
            isWithinRange: distance <= 100,
          ),
        ],
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

  test('opening the app shows the distance and that check-in is possible', () async {
    final attendance = _SiteAt(35);
    final notifier = HomeNotifier(
      attendance,
      _UnusedQueue(),
      _FixedLocation(),
      _Device(),
    );
    addTearDown(notifier.dispose);

    await notifier.checkLocation();

    expect(notifier.state.isWithinRange, isTrue);
    expect(notifier.state.isLocationLoading, isFalse);
    expect(notifier.state.locationStatus, 'داخل النطاق، يمكنك تسجيل الحضور');
    expect(notifier.state.locationName, 'المقر الرئيسي');
    expect(notifier.state.distanceText, 'تبعد 35 م عن الموقع');
    expect(attendance.requestedRadiusKm, nearbySearchRadiusKm);
  });

  test('far from the site it shows how much closer to get', () async {
    final notifier = HomeNotifier(
      _SiteAt(1350),
      _UnusedQueue(),
      _FixedLocation(),
      _Device(),
    );
    addTearDown(notifier.dispose);

    await notifier.checkLocation();

    expect(notifier.state.isWithinRange, isFalse);
    expect(notifier.state.locationStatus, 'خارج النطاق، لا يمكنك تسجيل الحضور');
    expect(notifier.state.locationName, 'أقرب موقع: المقر الرئيسي');
    expect(
      notifier.state.distanceText,
      'تبعد 1.4 كم، اقترب 1.3 كم لتصبح داخل النطاق',
    );
  });

  test('distances are shown in metres then kilometres', () {
    expect(formatDistance(8.4), '8 م');
    expect(formatDistance(999), '999 م');
    expect(formatDistance(2500), '2.5 كم');
    expect(formatDistance(23400), '23 كم');
  });
}
