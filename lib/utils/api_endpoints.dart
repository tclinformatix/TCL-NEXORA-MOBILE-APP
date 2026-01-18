/// The API endpoints class.
///
/// It contains the all the API endpoints needed for the app.
class ApiEndpoints {
  static const String login = '/auth/login/';
  static const String signup = '/auth/signup/';
  static const String verifyEmail = '/auth/verify-email/';
  static const String resendVerification = '/auth/resend-verification/';
  static const String tokenRefresh = '/auth/token/refresh/';

  static const String passwordResetRequest = '/auth/password-reset/request/';
  static const String passwordResetConfirm = '/auth/password-reset/confirm/';
  static const String changePassword = '/auth/change-password/';

  static const String logout = '/auth/logout/';

  static const String getUserDetails = 'auth/get-user-details/';
  static const String updateProfile = 'auth/update-profile/';

  static const String validateToken = '/auth/service/service-validate-token/';
}
