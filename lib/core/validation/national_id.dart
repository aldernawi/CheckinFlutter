import 'package:flutter/services.dart';

/// Rules for the Libyan national ID used to sign in.
abstract final class NationalId {
  static const length = 12;
  static const errorMessage = 'الرقم الوطني يجب أن يتكون من 12 رقماً بالضبط';

  static final _pattern = RegExp(r'^[0-9]{12}$');

  static bool isValid(String value) => _pattern.hasMatch(value.trim());

  static List<TextInputFormatter> get inputFormatters => [
    const ArabicDigitsFormatter(),
    FilteringTextInputFormatter.digitsOnly,
  ];
}

/// Converts Arabic-Indic digits to 0-9. Arabic keyboards can emit them, and
/// [FilteringTextInputFormatter.digitsOnly] would otherwise drop them.
class ArabicDigitsFormatter extends TextInputFormatter {
  const ArabicDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Each digit maps to exactly one digit, so the selection stays valid.
    return newValue.copyWith(
      text: newValue.text.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
        final code = match[0]!.codeUnitAt(0);
        final zero = code >= 0x06F0 ? 0x06F0 : 0x0660;
        return '${code - zero}';
      }),
    );
  }
}
