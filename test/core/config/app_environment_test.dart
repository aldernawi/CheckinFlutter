import 'package:checkin_flutter/core/config/app_environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default build targets the production server', () {
    expect(AppEnvironment.apiBaseUrl, 'https://checkin.nmcl.gov.ly/');
  });
}
