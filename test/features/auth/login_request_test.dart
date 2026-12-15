import 'package:checkin_flutter/core/models/login_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('login request identifies the employee by national ID', () {
    final json = LoginRequest(
      nationalId: '123456789012',
      password: 'secret',
      deviceId: 'device-1',
    ).toJson();

    expect(json['nationalId'], '123456789012');
    expect(json.containsKey('phone'), isFalse);
    expect(json['password'], 'secret');
    expect(json['deviceId'], 'device-1');
  });
}
