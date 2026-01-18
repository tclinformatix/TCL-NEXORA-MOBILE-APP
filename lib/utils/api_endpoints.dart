/// The API endpoints class.
///
/// It contains the all the API endpoints needed for the app.
class ApiEndpoints {
  static const String login = '/auth/login/';
  static const String signup = '/auth/signup/';
  static const String verifyEmail = '/auth/verify-email/';
  static const String resendVerification = '/auth/resend-verification/';
  static const String passwordResetRequest = '/auth/password-reset/request/';
  static const String passwordResetConfirm = '/auth/password-reset/confirm/';
  static const String logout = '/auth/logout/';
}
