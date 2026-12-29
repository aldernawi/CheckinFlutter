import 'dart:convert';
import 'dart:typed_data';

import 'package:checkin_flutter/core/config/app_environment.dart';
import 'package:checkin_flutter/core/network/api_client.dart';
import 'package:checkin_flutter/core/network/api_routes.dart';
import 'package:checkin_flutter/core/storage/secure_storage_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends SecureStorageService {
  _MemoryStorage(this.values) : super(const FlutterSecureStorage());

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> clearSession() async {
    values
      ..remove(StorageKeys.accessToken)
      ..remove(StorageKeys.refreshToken)
      ..remove(StorageKeys.employeeData)
      ..remove(StorageKeys.userRoleSet);
  }
}

/// Answers each request from [handler] and records the paths it saw.
class _FakeServer implements HttpClientAdapter {
  _FakeServer(this.handler);

  final (int, Map<String, dynamic>) Function(RequestOptions) handler;
  final paths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.path);
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _fail(String message) => {
  'success': false,
  'error': {'code': 'UNAUTHORIZED', 'message': message},
};

void main() {
  late Map<String, String> stored;

  ProviderContainer containerFor(_FakeServer server) {
    final container = ProviderContainer(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(_MemoryStorage(stored)),
        refreshDioProvider.overrideWithValue(
          Dio(BaseOptions(baseUrl: AppEnvironment.apiBaseUrl))
            ..httpClientAdapter = server,
        ),
      ],
    );
    container.read(dioProvider).httpClientAdapter = server;
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    stored = {
      StorageKeys.accessToken: 'expired-access',
      StorageKeys.refreshToken: 'stale-refresh',
    };
  });

  test('a refused refresh ends the session instead of hanging', () async {
    final server = _FakeServer((_) => (401, _fail('Unauthorized')));
    final container = containerFor(server);

    final response = await container
        .read(apiClientProvider)
        .get<Object>('api/v1/attendance/status')
        .timeout(const Duration(seconds: 5));

    expect(response.success, isFalse);
    expect(stored.containsKey(StorageKeys.accessToken), isFalse);
    expect(server.paths.where((p) => p == ApiRoutes.refresh), hasLength(1));
  });

  test('an accepted refresh retries the request once', () async {
    final server = _FakeServer((options) {
      if (options.path == ApiRoutes.refresh) {
        return (
          200,
          {
            'success': true,
            'data': {'accessToken': 'new-access', 'refreshToken': 'new-refresh'},
          },
        );
      }
      final auth = options.headers['Authorization'];
      return auth == 'Bearer new-access'
          ? (200, {'success': true, 'data': 'ok'})
          : (401, _fail('Unauthorized'));
    });
    final container = containerFor(server);

    final response = await container
        .read(apiClientProvider)
        .get<Object>('api/v1/attendance/status', converter: (v) => v)
        .timeout(const Duration(seconds: 5));

    expect(response.success, isTrue, reason: '${server.paths} $stored ${response.error?.message}');
    expect(stored[StorageKeys.refreshToken], 'new-refresh');
  });

  test('a request still refused after refresh is not retried again', () async {
    final server = _FakeServer((options) {
      if (options.path == ApiRoutes.refresh) {
        return (
          200,
          {
            'success': true,
            'data': {'accessToken': 'new-access', 'refreshToken': 'new-refresh'},
          },
        );
      }
      return (401, _fail('Device revoked'));
    });
    final container = containerFor(server);

    final response = await container
        .read(apiClientProvider)
        .get<Object>('api/v1/attendance/status')
        .timeout(const Duration(seconds: 5));

    expect(response.success, isFalse);
    expect(server.paths.where((p) => p == ApiRoutes.refresh), hasLength(1));
    expect(stored.containsKey(StorageKeys.accessToken), isFalse, reason: '${server.paths} $stored');
  });

  test('a failed sign-in returns the server message without refreshing', () async {
    final server = _FakeServer((_) => (401, _fail('بيانات الدخول غير صحيحة')));
    final container = containerFor(server);

    final response = await container
        .read(apiClientProvider)
        .post<Object>(ApiRoutes.login, data: const {})
        .timeout(const Duration(seconds: 5));

    expect(response.success, isFalse);
    expect(response.error?.message, 'بيانات الدخول غير صحيحة');
    expect(server.paths, [ApiRoutes.login]);
  });
}
