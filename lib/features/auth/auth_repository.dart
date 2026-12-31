import 'package:checkin_flutter/core/models/device_models.dart';
import 'package:checkin_flutter/core/models/employee_dto.dart';
import 'package:checkin_flutter/core/models/login_models.dart';
import 'package:checkin_flutter/core/notifications/attendance_reminder_service.dart';
import 'package:checkin_flutter/core/network/api_client.dart';
import 'package:checkin_flutter/core/network/api_routes.dart';
import 'package:checkin_flutter/core/network/auth_session_manager.dart';
import 'package:checkin_flutter/core/storage/secure_storage_service.dart';
import 'package:checkin_flutter/core/storage/employee_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthRepository {
  AuthRepository(
    this._apiClient,
    this._storage,
    this._sessionNotifier, {
    AttendanceReminderService? reminders,
  }) : _reminders = reminders;

  final AttendanceReminderService? _reminders;
  final ApiClient _apiClient;
  final SecureStorageService _storage;
  final AuthSessionNotifier _sessionNotifier;

  Future<({bool success, String? error})> login({
    required String nationalId,
    required String password,
    required String deviceId,
    String? deviceName,
    String deviceType = 'Android',
  }) async {
    final response = await _apiClient.post<LoginResponse>(
      ApiRoutes.login,
      data: LoginRequest(
        nationalId: nationalId.trim(),
        password: password,
        deviceId: deviceId,
        deviceName: deviceName,
        deviceType: deviceType,
      ).toJson(),
      converter: (value) =>
          value is Map<String, dynamic> ? LoginResponse.fromJson(value) : null,
    );

    if (response.success && response.data != null) {
      final data = response.data!;
      final roleSet = determineRoleSet(data.employee);
      await _sessionNotifier.saveSession(
        accessToken: data.accessToken,
        refreshToken: data.refreshToken,
        roleSet: roleSet,
      );
      await _storage.write(
        StorageKeys.employeeData,
        encodeEmployeeCache(data.employee),
      );
      await _apiClient.post<bool>(
        ApiRoutes.registerDevice,
        data: RegisterDeviceRequest(
          deviceId: deviceId,
          deviceName: deviceName,
          deviceType: deviceType,
          operatingSystem: deviceType,
        ).toJson(),
        converter: (value) => value is bool ? value : true,
      );
      return (success: true, error: null);
    }

    return (
      success: false,
      error: response.error?.message ?? 'فشل تسجيل الدخول',
    );
  }

  /// Tells the server this device has signed out, so it stops counting
  /// toward the employee's device limit, then clears the local session.
  /// The local sign-out happens even if the server cannot be reached.
  Future<void> logout() async {
    try {
      final deviceId = await _storage.read(StorageKeys.deviceInstallationId);
      await _apiClient
          .post<bool>(
            ApiRoutes.logout,
            queryParameters: {
              if (deviceId?.isNotEmpty == true) 'deviceId': deviceId,
            },
            converter: (value) => value is bool ? value : true,
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Signing out locally must never be blocked by the network.
    }
    // Choosing to sign out stops this employee's reminders on this phone.
    // An automatic sign-out after 30 minutes keeps them.
    await _reminders?.cancelAll();
    await _sessionNotifier.logout();
  }

  Future<({bool success, String? error})> forgotPassword(String _) async {
    return (
      success: false,
      error: 'خدمة استعادة كلمة المرور غير متاحة حالياً.',
    );
  }

  static AppUserRoleSet determineRoleSet(EmployeeDto employee) {
    final managerRoles = {
      'teamlead',
      'manager',
      'branchmanager',
      'hr',
      'hrmanager',
      'admin',
    };
    final fieldTypes = {2, 3, 4};
    final fieldRoles = {'fieldrep', 'salesrep', 'deliveryrep'};
    final normalizedRoles = employee.roles
        .map((role) => role.trim().toLowerCase())
        .toSet();

    if (employee.employeeType != null &&
        fieldTypes.contains(employee.employeeType)) {
      return AppUserRoleSet.fieldRep;
    }

    if (normalizedRoles.any(fieldRoles.contains)) {
      return AppUserRoleSet.fieldRep;
    }

    if (normalizedRoles.any(managerRoles.contains)) {
      return AppUserRoleSet.manager;
    }

    return AppUserRoleSet.employee;
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(secureStorageServiceProvider),
    ref.watch(authSessionProvider.notifier),
    reminders: ref.watch(attendanceReminderServiceProvider),
  ),
);
