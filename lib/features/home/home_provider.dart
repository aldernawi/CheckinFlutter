import 'dart:async';

import 'package:checkin_flutter/core/models/attendance_models.dart';
import 'package:checkin_flutter/core/notifications/attendance_reminder_service.dart';
import 'package:checkin_flutter/core/services/device_identity_service.dart';
import 'package:checkin_flutter/core/services/location_service.dart';
import 'package:checkin_flutter/features/attendance/attendance_repository.dart';
import 'package:checkin_flutter/offline/queue/offline_queue_item.dart';
import 'package:checkin_flutter/offline/queue/offline_queue_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum HomeLoadStatus { idle, loading, success, error }

const idleLocationStatus = 'جاري تحديد الموقع...';

/// How far to search for work sites, so the nearest one can be shown even
/// when the employee is far away. The server's own default is 5 km.
const nearbySearchRadiusKm = 50.0;

String formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} م';
  final km = meters / 1000;
  return '${km.toStringAsFixed(km < 10 ? 1 : 0)} كم';
}

class HomeState {
  const HomeState({
    required this.status,
    this.employeeName = '',
    this.shiftInfo = '',
    this.currentTime = '',
    this.currentDate = '',
    this.attendanceStatus,
    this.isCheckedIn = false,
    this.isCheckedOut = false,
    this.checkInTime,
    this.checkOutTime,
    this.locationStatus = idleLocationStatus,
    this.locationName = '',
    this.distanceText = '',
    this.isWithinRange = false,
    this.isLocationLoading = false,
    this.isActionLoading = false,
    this.errorMessage,
  });

  final HomeLoadStatus status;
  final String employeeName;
  final String shiftInfo;
  final String currentTime;
  final String currentDate;
  final AttendanceStatusResponse? attendanceStatus;
  final bool isCheckedIn;
  final bool isCheckedOut;
  final String? checkInTime;
  final String? checkOutTime;
  final String locationStatus;
  final String locationName;
  final String distanceText;
  final bool isWithinRange;
  final bool isLocationLoading;
  final bool isActionLoading;
  final String? errorMessage;

  HomeState copyWith({
    HomeLoadStatus? status,
    String? employeeName,
    String? shiftInfo,
    String? currentTime,
    String? currentDate,
    AttendanceStatusResponse? attendanceStatus,
    bool? isCheckedIn,
    bool? isCheckedOut,
    String? checkInTime,
    String? checkOutTime,
    String? locationStatus,
    String? locationName,
    String? distanceText,
    bool? isWithinRange,
    bool? isLocationLoading,
    bool? isActionLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HomeState(
      status: status ?? this.status,
      employeeName: employeeName ?? this.employeeName,
      shiftInfo: shiftInfo ?? this.shiftInfo,
      currentTime: currentTime ?? this.currentTime,
      currentDate: currentDate ?? this.currentDate,
      attendanceStatus: attendanceStatus ?? this.attendanceStatus,
      isCheckedIn: isCheckedIn ?? this.isCheckedIn,
      isCheckedOut: isCheckedOut ?? this.isCheckedOut,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime ?? this.checkOutTime,
      locationStatus: locationStatus ?? this.locationStatus,
      locationName: locationName ?? this.locationName,
      distanceText: distanceText ?? this.distanceText,
      isWithinRange: isWithinRange ?? this.isWithinRange,
      isLocationLoading: isLocationLoading ?? this.isLocationLoading,
      isActionLoading: isActionLoading ?? this.isActionLoading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class HomeNotifier extends StateNotifier<HomeState> {
  HomeNotifier(
    this._attendanceRepo,
    this._offlineQueue,
    this._locationService,
    this._deviceIdentity, {
    AttendanceReminderService? reminders,
  }) : _reminders = reminders,
       super(const HomeState(status: HomeLoadStatus.idle));

  final AttendanceReminderService? _reminders;

  final AttendanceRepository _attendanceRepo;
  final OfflineQueueRepository _offlineQueue;
  final LocationService _locationService;
  final DeviceIdentityService _deviceIdentity;

  /// Upper bound for one check-in or check-out, so the button can never
  /// spin forever whatever the network or GPS does.
  static const actionTimeout = Duration(minutes: 2);
  Timer? _timeTimer;

  Future<void> initialize() async {
    state = state.copyWith(status: HomeLoadStatus.loading);
    _startTimeUpdater();
    unawaited(checkLocation());
    unawaited(_reminders?.requestPermission());
    await _loadAttendanceStatus();
    state = state.copyWith(status: HomeLoadStatus.success);
  }

  /// Each location update gets a number, so a slow earlier check cannot
  /// overwrite the result of a newer one.
  int _locationRequest = 0;

  /// Finds the device, then shows the nearest work site, the distance to it
  /// and whether attendance can be recorded from here.
  Future<void> checkLocation() async {
    if (state.isActionLoading) return;
    final request = ++_locationRequest;
    state = state.copyWith(
      isLocationLoading: true,
      locationStatus: 'جاري تحديد الموقع...',
    );
    try {
      final position = await _locationService.getCurrentLocation();
      if (request != _locationRequest) return;
      state = state.copyWith(locationStatus: 'جاري حساب المسافة...');
      final nearby = await _attendanceRepo
          .getNearbyLocations(
            position.latitude,
            position.longitude,
            radiusKm: nearbySearchRadiusKm,
          )
          .timeout(const Duration(seconds: 45));
      if (request != _locationRequest) return;
      if (!nearby.success) {
        _showLocationProblem(
          nearby.error?.message ?? 'تعذر التحقق من موقع العمل',
        );
        return;
      }
      _showRange(nearby.data?.items ?? const []);
    } on TimeoutException {
      if (request == _locationRequest) {
        _showLocationProblem('انتهت مهلة الاتصال. اسحب للأسفل للمحاولة مجدداً.');
      }
    } catch (error) {
      if (request == _locationRequest) {
        _showLocationProblem(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (request == _locationRequest && !state.isActionLoading) {
        state = state.copyWith(isLocationLoading: false);
      }
    }
  }

  void _showLocationProblem(String message) {
    state = state.copyWith(
      isWithinRange: false,
      locationStatus: message,
      locationName: '',
      distanceText: '',
    );
  }

  /// Shows the nearest site and the range result. Returns the site the
  /// employee is inside, if any.
  NearbyLocationDto? _showRange(List<NearbyLocationDto> items) {
    if (items.isEmpty) {
      _showLocationProblem(
        'لا يوجد موقع عمل ضمن ${nearbySearchRadiusKm.round()} كم منك',
      );
      return null;
    }
    final inside = items.where((item) => item.isWithinRange).toList();
    final site = inside.isNotEmpty ? inside.first : items.first;
    final name = site.nameAr?.trim().isNotEmpty == true
        ? site.nameAr!
        : site.name;
    final distance = formatDistance(site.distanceInMeters);
    final action = state.isCheckedIn ? 'الانصراف' : 'الحضور';

    if (inside.isNotEmpty) {
      state = state.copyWith(
        isWithinRange: true,
        locationStatus: _insideRangeStatus(),
        locationName: name,
        distanceText: 'تبعد $distance عن الموقع',
      );
      return site;
    }

    final remaining = formatDistance(
      (site.distanceInMeters - site.radiusInMeters).clamp(0, double.infinity),
    );
    state = state.copyWith(
      isWithinRange: false,
      locationStatus: 'خارج النطاق، لا يمكنك تسجيل $action',
      locationName: 'أقرب موقع: $name',
      distanceText: 'تبعد $distance، اقترب $remaining لتصبح داخل النطاق',
    );
    return null;
  }

  void _startTimeUpdater() {
    _updateTime();
    _timeTimer?.cancel();
    _timeTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateTime(),
    );
  }

  void _updateTime() {
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final dateStr = _formatArabicDate(now);
    state = state.copyWith(currentTime: timeStr, currentDate: dateStr);
  }

  String _formatArabicDate(DateTime date) {
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    const weekdays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    return '${weekdays[date.weekday - 1]}، ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _loadAttendanceStatus() async {
    final response = await _attendanceRepo.getStatus();

    if (response.success && response.data != null) {
      final data = response.data!;
      final shift = data.shift;
      final shiftStr = shift != null
          ? '${shift.name}: ${shift.startTime} - ${shift.endTime}'
          : 'لا توجد وردية محددة';

      state = state.copyWith(
        attendanceStatus: data,
        isCheckedIn: data.isCheckedIn,
        isCheckedOut: data.isCheckedOut,
        checkInTime: data.checkInTime != null
            ? '${data.checkInTime!.hour.toString().padLeft(2, '0')}:${data.checkInTime!.minute.toString().padLeft(2, '0')}'
            : null,
        checkOutTime: data.checkOutTime != null
            ? '${data.checkOutTime!.hour.toString().padLeft(2, '0')}:${data.checkOutTime!.minute.toString().padLeft(2, '0')}'
            : null,
        shiftInfo: shiftStr,
      );
      // Reschedule with today's state: a reminder already acted on is
      // dropped, and the days ahead follow the current shift times.
      unawaited(_reminders?.syncWith(data));
    }
  }

  String _insideRangeStatus() {
    if (state.isCheckedOut) return 'أنت داخل نطاق موقع العمل';
    return 'داخل النطاق، يمكنك تسجيل ${state.isCheckedIn ? 'الانصراف' : 'الحضور'}';
  }

  Future<void> refresh() async {
    await Future.wait([_loadAttendanceStatus(), checkLocation()]);
  }

  /// Locates the device and records a check-in or check-out.
  ///
  /// Every outcome ends with the loading state cleared and the result shown
  /// in the location card and status message.
  Future<void> attendanceAction() async {
    if (state.isActionLoading) return;
    _locationRequest++;
    state = state.copyWith(
      isActionLoading: true,
      isLocationLoading: true,
      locationStatus: 'جاري تحديد الموقع...',
      locationName: '',
      distanceText: '',
      isWithinRange: false,
      clearError: true,
    );

    try {
      await _locateAndRecord().timeout(actionTimeout);
    } on TimeoutException {
      _fail('انتهت مهلة العملية. تحقق من الاتصال وحاول مرة أخرى.');
    } catch (error) {
      _fail(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      state = state.copyWith(isActionLoading: false, isLocationLoading: false);
    }
  }

  void _fail(String message) {
    state = state.copyWith(
      locationStatus: state.isWithinRange ? null : message,
      errorMessage: message,
    );
  }

  Future<void> _locateAndRecord() async {
    final position = await _locationService.getCurrentLocation();
    state = state.copyWith(
      isLocationLoading: false,
      locationStatus: 'جاري التحقق من نطاق موقع العمل...',
    );
    final device = await _deviceIdentity.getIdentity();
    await performAttendanceAction(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracy: position.accuracy,
      deviceId: device.id,
    );
  }

  Future<void> performAttendanceAction({
    required double latitude,
    required double longitude,
    required double accuracy,
    required String deviceId,
  }) async {
    final nearby = await _attendanceRepo.getNearbyLocations(
      latitude,
      longitude,
      radiusKm: nearbySearchRadiusKm,
    );
    if (!nearby.success) {
      final message = nearby.error?.message ?? 'تعذر التحقق من موقع العمل';
      _showLocationProblem(message);
      state = state.copyWith(errorMessage: message);
      return;
    }
    final location = _showRange(nearby.data?.items ?? const []);
    if (location == null) {
      state = state.copyWith(errorMessage: state.locationStatus);
      return;
    }

    final request = CheckinRequest(
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      deviceId: deviceId,
    );

    if (!state.isCheckedIn) {
      final response = await _attendanceRepo.checkin(request);
      if (response.success && response.data != null) {
        await _loadAttendanceStatus();
      } else {
        if (await _queueIfNetworkFailure(
          'attendance.checkin',
          request.toJson(),
          response.error?.code,
        )) {
          return;
        }
        state = state.copyWith(
          isActionLoading: false,
          errorMessage: response.error?.message ?? 'فشل تسجيل الحضور',
        );
        return;
      }
    } else if (!state.isCheckedOut) {
      final response = await _attendanceRepo.checkout(request);
      if (response.success && response.data != null) {
        await _loadAttendanceStatus();
      } else {
        if (await _queueIfNetworkFailure(
          'attendance.checkout',
          request.toJson(),
          response.error?.code,
        )) {
          return;
        }
        state = state.copyWith(
          isActionLoading: false,
          errorMessage: response.error?.message ?? 'فشل تسجيل الانصراف',
        );
        return;
      }
    }

    // The next step changed (check-in done, check-out next): say so.
    state = state.copyWith(
      isActionLoading: false,
      locationStatus: state.isWithinRange ? _insideRangeStatus() : null,
    );
  }

  Future<bool> _queueIfNetworkFailure(
    String operation,
    Map<String, dynamic> payload,
    String? errorCode,
  ) async {
    if (errorCode != 'NETWORK_ERROR') return false;
    await _offlineQueue.enqueue(
      OfflineQueueItem(
        id: '$operation-${DateTime.now().microsecondsSinceEpoch}',
        feature: 'attendance',
        operation: operation,
        payload: {
          ...payload,
          'isOffline': true,
          'localTimestamp': DateTime.now().toIso8601String(),
        },
        createdAt: DateTime.now(),
        status: OfflineQueueStatus.pending,
      ),
    );
    state = state.copyWith(
      isActionLoading: false,
      errorMessage: 'تم حفظ العملية للمزامنة عند عودة الاتصال',
    );
    return true;
  }

  @override
  void dispose() {
    _timeTimer?.cancel();
    super.dispose();
  }
}

final homeProvider = StateNotifierProvider<HomeNotifier, HomeState>(
  (ref) => HomeNotifier(
    ref.watch(attendanceRepositoryProvider),
    ref.watch(offlineQueueRepositoryProvider),
    ref.watch(locationServiceProvider),
    ref.watch(deviceIdentityServiceProvider),
    reminders: ref.watch(attendanceReminderServiceProvider),
  ),
);
