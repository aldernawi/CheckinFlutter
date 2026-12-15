import 'package:checkin_flutter/core/validation/national_id.dart';
import 'package:checkin_flutter/features/auth/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LoginStateStatus { idle, loading, success, error }

class LoginState {
  const LoginState({
    required this.status,
    this.nationalId = '',
    this.password = '',
    this.isPasswordVisible = false,
    this.errorMessage,
  });

  final LoginStateStatus status;
  final String nationalId;
  final String password;
  final bool isPasswordVisible;
  final String? errorMessage;

  LoginState copyWith({
    LoginStateStatus? status,
    String? nationalId,
    String? password,
    bool? isPasswordVisible,
    String? errorMessage,
  }) {
    return LoginState(
      status: status ?? this.status,
      nationalId: nationalId ?? this.nationalId,
      password: password ?? this.password,
      isPasswordVisible: isPasswordVisible ?? this.isPasswordVisible,
      errorMessage: errorMessage,
    );
  }
}

class LoginNotifier extends StateNotifier<LoginState> {
  LoginNotifier(this._repository)
    : super(const LoginState(status: LoginStateStatus.idle));

  final AuthRepository _repository;

  void updateNationalId(String value) {
    state = state.copyWith(nationalId: value, status: LoginStateStatus.idle);
  }

  void updatePassword(String value) {
    state = state.copyWith(password: value, status: LoginStateStatus.idle);
  }

  void togglePasswordVisibility() {
    state = state.copyWith(isPasswordVisible: !state.isPasswordVisible);
  }

  bool get canLogin =>
      state.nationalId.trim().isNotEmpty &&
      state.password.isNotEmpty &&
      state.status != LoginStateStatus.loading;

  Future<bool> login({
    required String deviceId,
    String? deviceName,
    required String deviceType,
  }) async {
    if (!canLogin) return false;

    if (!NationalId.isValid(state.nationalId)) {
      state = state.copyWith(
        status: LoginStateStatus.error,
        errorMessage: NationalId.errorMessage,
      );
      return false;
    }

    state = state.copyWith(status: LoginStateStatus.loading);

    final result = await _repository.login(
      nationalId: state.nationalId,
      password: state.password,
      deviceId: deviceId,
      deviceName: deviceName,
      deviceType: deviceType,
    );

    if (result.success) {
      state = state.copyWith(status: LoginStateStatus.success);
      return true;
    }

    state = state.copyWith(
      status: LoginStateStatus.error,
      errorMessage: result.error ?? 'فشل تسجيل الدخول',
    );
    return false;
  }
}

final loginProvider = StateNotifierProvider<LoginNotifier, LoginState>(
  (ref) => LoginNotifier(ref.watch(authRepositoryProvider)),
);
