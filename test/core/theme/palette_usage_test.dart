import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('presentation code does not retain the legacy repeated palette', () {
    const legacyOrRepeatedColors = [
      '0xFFDC2626',
      '0xFFEF4444',
      '0xFF10B981',
      '0xFFF59E0B',
      '0xFF3B82F6',
      '0xFF6B7280',
      '0xFF9CA3AF',
      '0xFFE5E7EB',
      '0xFFF8FAFC',
      '0xFFF9FAFB',
    ];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => !file.path.endsWith('app_colors.dart'));

    for (final file in files) {
      final source = file.readAsStringSync();
      for (final color in legacyOrRepeatedColors) {
        expect(source, isNot(contains(color)), reason: '${file.path}: $color');
      }
    }
  });
}
