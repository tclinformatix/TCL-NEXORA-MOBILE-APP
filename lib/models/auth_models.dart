import 'user_model.dart';

class LoginResult {
  final AuthTokens tokens;
  final User user;
  final bool? superUser;

  LoginResult({required this.tokens, required this.user, this.superUser});

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      tokens: AuthTokens.fromJson(json),
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      superUser: json['super_user'] as bool?,
    );
  }
}

class SignupResult {
  final String userId;
  final String message;

  SignupResult({required this.userId, required this.message});

  factory SignupResult.fromJson(Map<String, dynamic> json) {
    return SignupResult(
      userId: json['user_id'] as String,
      message: (json['message'] as String?) ?? 'Account created. Please verify your email.',
    );
  }
}

class PasswordResetRequestResult {
  final String? userId;
  final String message;

  PasswordResetRequestResult({required this.userId, required this.message});

  factory PasswordResetRequestResult.fromJson(Map<String, dynamic> json) {
    return PasswordResetRequestResult(
      userId: json['user_id'] as String?,
      message: (json['message'] as String?) ?? 'Reset code sent.',
    );
  }
}
