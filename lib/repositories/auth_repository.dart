import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/auth_models.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../services/push/device_registration.dart';
import '../utils/api_endpoints.dart';
import '../utils/api_exception.dart';
import '../utils/custom_debug_print.dart';

/// A sign-in to an account still on its default password. No session is given:
/// [token] only changes the password ([AuthRepository.changeDefaultPassword])
/// and lapses after ten minutes.
class PasswordChangeRequiredException implements Exception {
  final String token;
  final String message;

  const PasswordChangeRequiredException({
    required this.token,
    required this.message,
  });
}

/// AuthRepository class for handling authentication-related operations.
///
/// It uses [ApiService] to make API requests and [AuthStorage] to store and retrieve authentication data.
class AuthRepository {
  final ApiService _apiService;
  final AuthStorage _authStorage;
  final DeviceRegistration? _device;

  /// [device] adds this device's push token to a sign-in, so notifications
  /// reach it from the first moment of the session.
  AuthRepository({
    required ApiService apiService,
    required AuthStorage authStorage,
    DeviceRegistration? device,
  })  : _apiService = apiService,
        _authStorage = authStorage,
        _device = device;


  /// Verifies the email of a user with the given user ID and verification code.
  ///
  /// If the verification is successful, the user is signed in: it saves the tokens and user data, as
  /// [signIn] does, and clears the pending user ID storage.
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<VerifyEmailResult> verifyEmail({required String userId, required String verificationCode}) async {
    final device = await _device?.payload() ?? const <String, String>{};
    final response = await _apiService.post(
      ApiEndpoints.verifyEmail,
      data: {
        'user_id': userId,
        'verification_code': verificationCode,
        ...device,
      },
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.data);
    customDebugPrint("Verify email response status: ${response.statusCode}\n: ${response.data}");

    if (response.statusCode! >= 200 && response.statusCode! < 300) {
      final result = VerifyEmailResult.fromJson(decoded);
      _device?.confirmed(device);
      await _authStorage.saveTokens(result.tokens);
      await _authStorage.saveUser(result.user);
      await _authStorage.clearPendingUserId();
      return result;
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Email verification failed',
      details: decoded,
    );
  }

  /// Resends the verification code for a user with the given user ID.
  ///
  /// If the resend is successful, it returns a [ResendVerificationResult] object with the appropriate message.
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<ResendVerificationResult> resendVerification({required String userId}) async {
    final response = await _apiService.post(
      ApiEndpoints.resendVerification,
      data: {
        'user_id': userId,
      },
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.data);
    customDebugPrint("Resend verification response status: ${response.statusCode}\n: ${response.data}");

    if (response.statusCode! >= 200 && response.statusCode! < 300) {
      return ResendVerificationResult.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to resend verification code',
      details: decoded,
    );
  }

  /// Signs in a user with the given identifier and password.
  ///
  /// If the user is verified, it saves the tokens and user data in the storage,
  /// and clears the pending user ID storage.
  /// If the user is not verified, it saves the user ID in the pending user ID storage.
  /// If the account is on its default password, nothing is saved and it throws a
  /// [PasswordChangeRequiredException].
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<LoginResult> signIn({required String identifier, required String password}) async {
    final device = await _device?.payload() ?? const <String, String>{};
    final response = await _apiService.post(
      ApiEndpoints.login,
      data: {
        'identifier': identifier,
        'password': password,
        ...device,
      },
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.data);
    customDebugPrint("Sign in response status: ${response.statusCode}");

    // if (response.statusCode >= 200 && response.statusCode < 300) {
    //   debugPrint('1. signIn[$reqId] success status=${response.statusCode}');
    //   final result = LoginResult.fromJson(decoded);
    //   await _authStorage.saveTokens(result.tokens);
    //   await _authStorage.saveUser(result.user);
    //   await _authStorage.clearPendingUserId();
    //   debugPrint('2. signIn[$reqId] success status=${response.statusCode}');
    //   return result;
    // }

    if (response.statusCode! >= 200 &&
        response.statusCode! < 300 &&
        decoded['password_change_required'] == true) {
      throw PasswordChangeRequiredException(
        token: decoded['access'] as String,
        message:
            _extractMessage(decoded) ?? 'Please set a new password to continue.',
      );
    }

    if (response.statusCode! >= 200 && response.statusCode! < 300) {
      try {
        final result = LoginResult.fromJson(decoded);
        _device?.confirmed(device);

        await _authStorage.saveTokens(result.tokens);

        await _authStorage.saveUser(result.user);

        await _authStorage.clearPendingUserId();
        return result;
      } catch (e, st) {
        customDebugPrint('signIn ERROR in success path: $e');
        customDebugPrint('$st');
        rethrow;
      }
    }

    if (decoded['error'] == 'Email not verified' && decoded['user_id'] != null) {
      await _authStorage.savePendingUserId(decoded['user_id'] as String);
    }

    customDebugPrint('signIn FAIL status=${response.statusCode} body=${response.data}');
    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Authentication failed',
      details: decoded,
    );
  }

  /// Signs up a new user with the given employee ID or email, password, and password confirmation.
  ///
  /// If the signup is successful, it saves the user ID in the pending user ID storage.
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<SignupResult> signUp({
    required String employeeIdOrEmail,
    required String password,
    required String passwordConfirm,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.signup,
      data: {
        'employee_id_or_email': employeeIdOrEmail,
        'password': password,
        'password_confirm': passwordConfirm,
      },
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.data);

    if (response.statusCode == 201 || response.statusCode == 200) {
      final result = SignupResult.fromJson(decoded);
      await _authStorage.savePendingUserId(result.userId);
      return result;
    }

    customDebugPrint('signUp FAIL status=${response.statusCode} body=${response.data}');

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Signup failed',
      details: decoded,
    );
  }

  /// Requests a password reset for the given identifier.
  ///
  /// If the request is successful, it saves the user ID in the reset user ID storage.
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<PasswordResetRequestResult> requestPasswordReset({required String identifier}) async {
    final response = await _apiService.post(
      ApiEndpoints.passwordResetRequest,
      data: {'identifier': identifier},
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.data);

    if (response.statusCode! >= 200 && response.statusCode! < 300) {
      final result = PasswordResetRequestResult.fromJson(decoded);
      if (result.userId != null) {
        await _authStorage.saveResetUserId(result.userId!);
      }
      return result;
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Password reset request failed',
      details: decoded,
    );
  }

  /// Sets a first password with the [token] a sign-in on the default one was
  /// given, and signs the user in.
  ///
  /// The token is sent by hand: it is not a stored session, so it must neither
  /// be swapped for the stored one nor refreshed on a 401.
  Future<PasswordChangeResult> changeDefaultPassword({
    required String token,
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    final response = await _apiService.dio.post<dynamic>(
      ApiEndpoints.changePassword,
      data: {
        'current_password': currentPassword,
        'new_password': newPassword,
        'confirm_new_password': confirmNewPassword,
      },
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
        extra: const {'requiresAuth': false},
      ),
    );

    final decoded = _safeDecode(response.data);

    if (response.statusCode! >= 200 && response.statusCode! < 300) {
      final result = PasswordChangeResult.fromJson(decoded);
      await _authStorage.saveTokens(result.tokens);
      await _authStorage.saveUser(result.user);
      await _authStorage.clearPendingUserId();
      return result;
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: response.statusCode == 401
          ? 'Your sign-in has expired. Please sign in again.'
          : _extractMessage(decoded) ?? 'Failed to change password',
      details: decoded,
    );
  }

  /// Changes the logged-in user's password.
  ///
  /// The server ends every token the account held and answers with new ones,
  /// which are saved; without them the next request would sign the user out.
  /// Returns the server's message and the user as they now are. Otherwise it
  /// throws an [ApiException] with the appropriate error message.
  Future<({String message, User? user})> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.changePassword,
      data: {
        'current_password': currentPassword,
        'new_password': newPassword,
        'confirm_new_password': confirmNewPassword,
      },
      requiresAuth: true,
    );

    final decoded = _safeDecode(response.data);

    if (response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded['access'] is String && decoded['refresh'] is String) {
        final result = PasswordChangeResult.fromJson(decoded);
        await _authStorage.saveTokens(result.tokens);
        await _authStorage.saveUser(result.user);
        return (message: result.message, user: result.user);
      }
      final message = decoded['message'];
      return (
        message: message is String && message.isNotEmpty
            ? message
            : 'Password changed successfully',
        user: null,
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to change password',
      details: decoded,
    );
  }

  /// Retrieves the cached user data from the storage.
  ///
  /// Returns null if the user data is not found.
  Future<User?> getCachedUser() => _authStorage.readUser();

  Future<String?> getPendingUserId() => _authStorage.readPendingUserId();

  /// Checks if there is an access token in the storage.
  ///
  /// Returns true if there is an access token, false otherwise.
  Future<bool> hasAccessToken() async {
    final token = await _authStorage.readAccessToken();
    return token != null && token.isNotEmpty;
  }

  /// Signs out the current user: ends the login on the server, then clears the
  /// tokens and user data from the storage.
  ///
  /// Ending the login is what stops the server pushing this account's
  /// notifications to this device, so it is tried first. It is not waited on for
  /// long, and a failure (no network, a session already over) never keeps the
  /// user signed in here.
  Future<void> signOut() async {
    try {
      await _endServerSession().timeout(const Duration(seconds: 4));
    } on Object catch (error) {
      customDebugPrint('Server logout skipped: $error');
    }
    await _authStorage.clearAll();
  }

  /// Asks the server to end this login. An expired access token is replaced
  /// once and the call repeated. The bearer header is sent by hand: a rejected
  /// token must not sign the user out through the interceptor halfway through
  /// signing out.
  Future<void> _endServerSession() async {
    Future<int?> attempt() async {
      final access = await _authStorage.readAccessToken();
      final refresh = await _authStorage.readRefreshToken();
      if (access == null || access.isEmpty) return null;
      final response = await _apiService.dio.post<dynamic>(
        ApiEndpoints.logout,
        data: {if (refresh != null && refresh.isNotEmpty) 'refresh': refresh},
        options: Options(
          headers: {'Authorization': 'Bearer $access'},
          extra: const {'requiresAuth': false},
        ),
      );
      return response.statusCode;
    }

    if (await attempt() == 401 && await _apiService.refreshSession()) {
      await attempt();
    }
  }

  /// Safely decodes the JSON response body.
  ///
  /// Returns an empty map if the body is empty.
  Map<String, dynamic> _safeDecode(dynamic body) {
    if (body == null) return <String, dynamic>{};
    if (body is Map<String, dynamic>) return body;
    if (body is Map) return body.cast<String, dynamic>();
    if (body is! String) return <String, dynamic>{};
    if (body.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// Extracts the error message from the decoded JSON response.
  ///
  /// Returns null if the error message is not found.
  String? _extractMessage(Map<String, dynamic> decoded) {
    if (decoded.containsKey('error')) {
      final error = decoded['error'];
      if (error is String && error.isNotEmpty) {
        return error;
      }
      else {
        return null;
      }
    }
    else if (decoded.containsKey('message')) {
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return message;
    }

    return null;
  }
}
