import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/auth_models.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../utils/api_endpoints.dart';
import '../utils/api_exception.dart';
import '../utils/custom_debug_print.dart';

class AuthRepository {
  final ApiService _apiService;
  final AuthStorage _authStorage;

  AuthRepository({required ApiService apiService, required AuthStorage authStorage})
      : _apiService = apiService,
        _authStorage = authStorage;

  Future<LoginResult> signIn({required String identifier, required String password}) async {
    final response = await _apiService.post(
      ApiEndpoints.login,
      {
        'identifier': identifier,
        'password': password,
      },
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.body);
    customDebugPrint("Sign in response status: ${response.statusCode}\n: ${response.body}");

    // if (response.statusCode >= 200 && response.statusCode < 300) {
    //   debugPrint('1. signIn[$reqId] success status=${response.statusCode}');
    //   final result = LoginResult.fromJson(decoded);
    //   await _authStorage.saveTokens(result.tokens);
    //   await _authStorage.saveUser(result.user);
    //   await _authStorage.clearPendingUserId();
    //   debugPrint('2. signIn[$reqId] success status=${response.statusCode}');
    //   return result;
    // }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        final result = LoginResult.fromJson(decoded);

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

    customDebugPrint('signIn FAIL status=${response.statusCode} body=${response.body}');
    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Authentication failed',
      details: decoded,
    );
  }

  Future<SignupResult> signUp({
    required String employeeIdOrEmail,
    required String password,
    required String passwordConfirm,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.signup,
      {
        'employee_id_or_email': employeeIdOrEmail,
        'password': password,
        'password_confirm': passwordConfirm,
      },
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.body);

    if (response.statusCode == 201 || response.statusCode == 200) {
      final result = SignupResult.fromJson(decoded);
      await _authStorage.savePendingUserId(result.userId);
      return result;
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Signup failed',
      details: decoded,
    );
  }

  Future<PasswordResetRequestResult> requestPasswordReset({required String identifier}) async {
    final response = await _apiService.post(
      ApiEndpoints.passwordResetRequest,
      {'identifier': identifier},
      requiresAuth: false,
    );

    final decoded = _safeDecode(response.body);

    if (response.statusCode == 200) {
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

  Future<User?> getCachedUser() => _authStorage.readUser();

  Future<bool> hasAccessToken() async {
    final token = await _authStorage.readAccessToken();
    return token != null && token.isNotEmpty;
  }

  Future<void> signOut() async {
    await _authStorage.clearAll();
  }

  Map<String, dynamic> _safeDecode(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  String? _extractMessage(Map<String, dynamic> decoded) {
    if (decoded.containsKey('error')) {
      final error = decoded['error'];
      if (error is String && error.isNotEmpty) return error;
    }
    else {
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return message;
    }

    return null;
  }
}
