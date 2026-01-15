import 'user_model.dart';

/// LoginResult class for parsing the login response into a LoginResult model class object.
class LoginResult {
  final AuthTokens tokens;
  final User user;
  final bool? superUser;

  LoginResult({required this.tokens, required this.user, this.superUser});

  /// Factory method for creating a LoginResult object from a JSON map.
  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      tokens: AuthTokens.fromJson(json),
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      superUser: json['super_user'] as bool?,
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
