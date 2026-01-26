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
  /// Password validation Regular Expression.
  ///
  /// ^(?=.*[a-z]) :
  /// Must contain at least one lowercase letter.
  ///
  /// (?=.*[A-Z]) : Must contain at least one uppercase letter.
  ///
  /// (?=.*\d) : Must contain at least one digit
  ///
  /// [a-zA-Z\d]+$ : Must consist ONLY of alphanumeric characters (no spaces/symbols)
  static final RegExp passwordRegex = RegExp(r'(?=.*\d)[a-zA-Z\d]+$');

  /// Password validation function.
  ///
  /// Returns `null` if the password is valid.
  /// Returns a string error message if the password is
  /// less than 8 characters long, or is invalid,
  /// based on the regular expression [passwordRegex].
  static String? validateNewPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!passwordRegex.hasMatch(value)) {
      return 'Password must contain at least one uppercase letter, one lowercase letter, and one number';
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
