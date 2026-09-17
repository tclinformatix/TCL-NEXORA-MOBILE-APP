import 'package:flutter/services.dart';

class InputFormatting {
  static final TextInputFormatter digitsOnly =
      FilteringTextInputFormatter.digitsOnly;

  static final TextInputFormatter lettersOnly =
  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z]'));

  static final TextInputFormatter noWhitespace =
  FilteringTextInputFormatter.deny(RegExp(r'\s'));

  static final TextInputFormatter singleLine =
  FilteringTextInputFormatter.deny(RegExp(r'[\r\n]'));

  static TextInputFormatter toDecimalPlaces({int decimalPlaces = 2}) {
    assert(decimalPlaces >= 0);

    return TextInputFormatter.withFunction((oldValue, newValue) {
      final regex = RegExp('^\\d*\\.?\\d{0,$decimalPlaces}\$');

      return regex.hasMatch(newValue.text)
          ? newValue
          : oldValue;
    });
  }

  static TextInputFormatter get alphanumeric {
    return _validated(RegExp(r'^[a-zA-Z0-9]*$'));
  }

  static TextInputFormatter get alphanumericWithSpaces {
    return _validated(RegExp(r'^[a-zA-Z0-9 ]*$'));
  }

  static TextInputFormatter get signedInteger {
    return _validated(RegExp(r'^-?\d*$'));
  }

  static TextInputFormatter signedDecimal({
    int decimalPlaces = 2,
  }) {
    assert(decimalPlaces >= 0);

    return _validated(
      RegExp('^-?\\d*\\.?\\d{0,$decimalPlaces}\$'),
    );
  }

  static TextInputFormatter get percentage {
    return TextInputFormatter.withFunction((oldValue, newValue) {
      if (newValue.text.isEmpty) {
        return newValue;
      }

      final value = double.tryParse(newValue.text);

      if (value == null || value < 0 || value > 100) {
        return oldValue;
      }

      return newValue;
    });
  }

  static TextInputFormatter percentageWithDecimalPlaces(
      int decimalPlaces,
      ) {
    assert(decimalPlaces >= 0);

    return TextInputFormatter.withFunction((oldValue, newValue) {
      if (newValue.text.isEmpty) {
        return newValue;
      }

      final regex = RegExp(
        '^\\d*\\.?\\d{0,$decimalPlaces}\$',
      );

      if (!regex.hasMatch(newValue.text)) {
        return oldValue;
      }

      // Allow temporary editing states such as "10."
      if (newValue.text.endsWith('.')) {
        return newValue;
      }

      final value = double.tryParse(newValue.text);

      if (value == null || value > 100) {
        return oldValue;
      }

      return newValue;
    });
  }

  static TextInputFormatter maxLength(int length) {
    return LengthLimitingTextInputFormatter(length);
  }

  static TextInputFormatter get lowercase {
    return TextInputFormatter.withFunction((oldValue, newValue) {
      return newValue.copyWith(
        text: newValue.text.toLowerCase(),
        selection: newValue.selection,
        composing: TextRange.empty,
      );
    });
  }

  static TextInputFormatter get uppercase {
    return TextInputFormatter.withFunction((oldValue, newValue) {
      return newValue.copyWith(
        text: newValue.text.toUpperCase(),
        selection: newValue.selection,
        composing: TextRange.empty,
      );
    });
  }

  static TextInputFormatter get phoneNumber {
    return _validated(RegExp(r'^\+?[0-9]*$'));
  }

  static TextInputFormatter get hex {
    return _validated(RegExp(r'^[a-fA-F0-9]*$'));
  }

  static TextInputFormatter get slug {
    // example: my-product-name-123
    return _validated(RegExp(r'^[a-zA-Z0-9-]*$'));
  }

  static TextInputFormatter _validated(RegExp regex) {
    return TextInputFormatter.withFunction((oldValue, newValue) {
      return regex.hasMatch(newValue.text)
          ? newValue
          : oldValue;
    });
  }
}