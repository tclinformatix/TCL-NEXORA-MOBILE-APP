import 'package:email_validator/email_validator.dart';

/// Email validation class.
///
/// Uses the [EmailValidator] package
///
/// https://pub.dev/packages/email_validator
///
/// to validate the email.
class EmailValidation {
  static String? validate(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your email';
    }
    if (EmailValidator.validate(value)) {
      return null;
    } else {
      return 'Please enter a valid email';
    }
  }
}

/// Email and ID validation class for authentication.
///
/// Uses the [EmailValidator] package
///
/// https://pub.dev/packages/email_validator
///
/// to validate the email, and a regular expression to validate the ID.
class EmailAndIdValidation {
  // static final RegExp idRegex = RegExp(r'[a-zA-Z\d]+$');

  static String? validate(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your employee ID or email';
    }
    else if (!value.contains("@")) {
      return null;
    }
    else if (EmailValidator.validate(value) /*|| idRegex.hasMatch(value)*/) {
      return null;
    } else {
      return 'Please enter a valid email or employee ID';
    }
  }
}

/// Password validation class.
class PasswordValidation {
  /// Validates a password being chosen. The server and the web ask only for 8
  /// characters or more, of any kind.
  ///
  /// Returns `null` if the password is valid.
  static String? validateNewPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    return null; // Return null if the password is valid
  }

  static String? validateExistingPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }

    return null; // Return null if the password is valid
  }
}

class TextFormFieldValidation {
  static String? validate(String? value) {
    if (value == null || value.isEmpty) {
      return "This field is required";
    }
    return null;
  }
}
