import 'package:checkin_flutter/core/theme/app_colors.dart';
import 'package:checkin_flutter/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('corporate theme exposes the approved primary component colors', () {
    final theme = AppTheme.light;

    expect(theme.colorScheme.primary, AppColors.primary);
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.cardTheme.color, AppColors.surface);
    expect(theme.navigationBarTheme.backgroundColor, AppColors.navy);
    expect(theme.navigationBarTheme.indicatorColor, AppColors.gold);
    expect(
      theme.elevatedButtonTheme.style?.backgroundColor?.resolve({}),
      AppColors.primary,
    );
    expect(
      theme.inputDecorationTheme.focusedBorder?.borderSide.color,
      AppColors.primary,
    );
  });

  test('semantic foreground text meets normal-text contrast on surfaces', () {
    for (final color in [
      AppColors.successText,
      AppColors.warningText,
      AppColors.dangerText,
      AppColors.infoText,
    ]) {
      expect(
        _contrastRatio(color, AppColors.surface),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}

double _contrastRatio(Color first, Color second) {
  final lighter = first.computeLuminance() > second.computeLuminance()
      ? first
      : second;
  final darker = identical(lighter, first) ? second : first;
  return (lighter.computeLuminance() + 0.05) /
      (darker.computeLuminance() + 0.05);
}
