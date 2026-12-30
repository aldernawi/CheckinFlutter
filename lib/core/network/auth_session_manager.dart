import 'dart:async';

import 'package:checkin_flutter/core/storage/secure_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppUserRoleSet { employee, manager, fieldRep }

String homeRouteForRole(AppUserRoleSet roleSet) {
  switch (roleSet) {
    case AppUserRoleSet.manager:
      return '/manager/home';
    case AppUserRoleSet.fieldRep:
      return '/field/home';
    case AppUserRoleSet.employee:
      return '/main/home';
  }
}

String requestsRouteForRole(AppUserRoleSet roleSet) {
  switch (roleSet) {
    case AppUserRoleSet.manager:
      return '/manager/requests';
    case AppUserRoleSet.fieldRep:
      return '/field/requests';
    case AppUserRoleSet.employee:
      return '/main/requests';
  }
}

class AuthSessionState {
  const AuthSessionState({
    required this.isAuthenticated,
    required this.roleSet,
    this.timedOut = false,
  });

  final bool isAuthenticated;
  final AppUserRoleSet roleSet;

  /// True when the last session ended because [sessionDuration] passed, so
  /// the sign-in screen can say why.
  final bool timedOut;

  AuthSessionState copyWith({
    bool? isAuthenticated,
    AppUserRoleSet? roleSet,
    bool? timedOut,
  }) {
    return AuthSessionState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      roleSet: roleSet ?? this.roleSet,
      timedOut: timedOut ?? this.timedOut,
    );
  }
}

/// How long a sign-in lasts. After this the employee is signed out
/// automatically and must sign in again, counted from the moment of sign-in.
const sessionDuration = Duration(minutes: 30);

const sessionTimedOutMessage =
    'انتهت مدة الجلسة (30 دقيقة). سجّل الدخول مجدداً.';

class AuthSessionNotifier extends StateNotifier<AuthSessionState> {
  AuthSessionNotifier(this._storage, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(
        const AuthSessionState(
          isAuthenticated: false,
          roleSet: AppUserRoleSet.employee,
        ),
      );

  final SecureStorageService _storage;
  final DateTime Function() _clock;
  Timer? _sessionTimer;

  final StreamController<void> _sessionExpiredController =
      StreamController<void>.broadcast();

  Stream<void> get onSessionExpired => _sessionExpiredController.stream;

  Future<void> bootstrap() async {
    final token = await _storage.read(StorageKeys.accessToken);
    final storedRole = await _storage.read(StorageKeys.userRoleSet);
    final roleSet = AppUserRoleSet.values.firstWhere(
      (role) => role.name == storedRole,
      orElse: () => AppUserRoleSet.employee,
    );
    state = state.copyWith(
      isAuthenticated: token?.isNotEmpty == true,
      roleSet: roleSet,
    );
    if (state.isAuthenticated) {
      // Sessions from before this rule have no start time: count from now.
      final started = await _storage.read(StorageKeys.sessionStartedAt);
      if (started == null) {
        await _storage.write(
          StorageKeys.sessionStartedAt,
          _clock().toUtc().toIso8601String(),
        );
      }
      await enforceSessionLimit();
    }
  }

  /// Signs out if [sessionDuration] has passed since sign-in, otherwise
  /// schedules the sign-out for the remaining time.
  ///
  /// Timers do not run while the phone has the app suspended, so this is
  /// also called when the app returns to the foreground.
  Future<void> enforceSessionLimit() async {
    _sessionTimer?.cancel();
    if (!state.isAuthenticated) return;
    final started = DateTime.tryParse(
      await _storage.read(StorageKeys.sessionStartedAt) ?? '',
    );
    final remaining = started == null
        ? Duration.zero
        : started.add(sessionDuration).difference(_clock());
    if (remaining <= Duration.zero) {
      await _timeOut();
      return;
    }
    _sessionTimer = Timer(remaining, _timeOut);
  }

  Future<void> _timeOut() async {
    if (!state.isAuthenticated) return;
    await logout();
    state = state.copyWith(timedOut: true);
  }

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    AppUserRoleSet roleSet = AppUserRoleSet.employee,
  }) async {
    await _storage.write(StorageKeys.accessToken, accessToken);
    await _storage.write(StorageKeys.refreshToken, refreshToken);
    await _storage.write(StorageKeys.userRoleSet, roleSet.name);
    await _storage.write(
      StorageKeys.sessionStartedAt,
      _clock().toUtc().toIso8601String(),
    );

    state = state.copyWith(
      isAuthenticated: true,
      roleSet: roleSet,
      timedOut: false,
    );
    await enforceSessionLimit();
  }

  Future<void> logout() async {
    _sessionTimer?.cancel();
    await _storage.clearSession();
    state = state.copyWith(isAuthenticated: false);
  }

  Future<void> expireSession() async {
    await logout();
    _sessionExpiredController.add(null);
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _sessionExpiredController.close();
    super.dispose();
  }
}

final authSessionProvider =
    StateNotifierProvider<AuthSessionNotifier, AuthSessionState>(
      (ref) => AuthSessionNotifier(ref.watch(secureStorageServiceProvider)),
    );
