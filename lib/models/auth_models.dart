import 'dart:developer';

import 'user_model.dart';

/// LoginResult class for parsing the login response into a LoginResult model class object.
class LoginResult {
  final AuthTokens tokens;
  final User user;

  LoginResult({required this.tokens, required this.user,});

  /// Factory method for creating a LoginResult object from a JSON map.
  factory LoginResult.fromJson(Map<String, dynamic> json) {
    log("\nLogin response: $json\n");
    final userMap = json['user'] as Map<String, dynamic>;
    userMap['super_user'] = json['super_user'] as bool?;
    return LoginResult(
      tokens: AuthTokens.fromJson(json),
      user: User.fromJson(userMap),
    );
  }
}

/// SignupResult class for parsing the signup response into a SignupResult model class object.
class SignupResult {
  final String userId;
  final String message;

  SignupResult({required this.userId, required this.message});

  /// Factory method for creating a SignupResult object from a JSON map.
  factory SignupResult.fromJson(Map<String, dynamic> json) {
    return SignupResult(
      userId: json['user_id'] as String,
      message: (json['message'] as String?) ?? 'Account created. Please verify your email.',
    );
  }
}

/// PasswordResetRequestResult class for parsing the password reset request response into a PasswordResetRequestResult model class object.
class PasswordResetRequestResult {
  final String? userId;
  final String message;

  PasswordResetRequestResult({required this.userId, required this.message});

  /// Factory method for creating a PasswordResetRequestResult object from a JSON map.
  factory PasswordResetRequestResult.fromJson(Map<String, dynamic> json) {
    return PasswordResetRequestResult(
      userId: json['user_id'] as String?,
      message: (json['message'] as String?) ?? 'Reset code sent.',
    );
  }
}

/// VerifyEmailResult class for parsing the verify email response into a VerifyEmailResult model class object.
class VerifyEmailResult {
  final AuthTokens tokens;
  final String message;

  VerifyEmailResult({required this.tokens, required this.message});

  /// Factory method for creating a VerifyEmailResult object from a JSON map.
  factory VerifyEmailResult.fromJson(Map<String, dynamic> json) {
    return VerifyEmailResult(
      tokens: AuthTokens.fromJson(json),
      message: (json['message'] as String?) ?? 'Email verified successfully.',
    );
  }
}

/// ResendVerificationResult class for parsing the resend verification response into a ResendVerificationResult model class object.
class ResendVerificationResult {
  final String message;

  ResendVerificationResult({required this.message});

  /// Factory method for creating a ResendVerificationResult object from a JSON map.
  factory ResendVerificationResult.fromJson(Map<String, dynamic> json) {
    return ResendVerificationResult(
      message: (json['message'] as String?) ?? 'Verification code sent successfully',
    );
  }
}
