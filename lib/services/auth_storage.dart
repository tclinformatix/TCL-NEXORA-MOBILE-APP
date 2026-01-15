import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user_model.dart';

/// AuthStorage class for storing and retrieving authentication data.
///
/// It uses [FlutterSecureStorage] to store and retrieve data securely.
/// The data is stored in the device's secure storage.
class AuthStorage {
  static const _keyAccessToken = 'access_token';
  static const _keyRefreshToken = 'refresh_token';
  static const _keyUserData = 'user_data';
  static const _keyPendingUserId = 'pending_user_id';
  static const _keyResetUserId = 'reset_user_id';

  final FlutterSecureStorage _storage;

  AuthStorage({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  /// Saves the access and refresh tokens.
  Future<void> saveTokens(AuthTokens tokens) async {
    await _storage.write(key: _keyAccessToken, value: tokens.access);
    await _storage.write(key: _keyRefreshToken, value: tokens.refresh);
  }

  /// Reads the access token.
  ///
  /// Returns null if the token is not found.
  Future<String?> readAccessToken() => _storage.read(key: _keyAccessToken);

  /// Reads the refresh token.
  ///
  /// Returns null if the token is not found.
  Future<String?> readRefreshToken() => _storage.read(key: _keyRefreshToken);

  /// Clears the access and refresh tokens.
  Future<void> clearTokens() async {
    await _storage.delete(key: _keyAccessToken);
    await _storage.delete(key: _keyRefreshToken);
  }

  /// Saves the user data.
  Future<void> saveUser(User user) async {
    await _storage.write(key: _keyUserData, value: jsonEncode(user.toJson()));
  }

  /// Reads the user data.
  ///
  /// Returns null if the user data is not found.
  Future<User?> readUser() async {
    final raw = await _storage.read(key: _keyUserData);
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return User.fromJson(decoded);
  }

  /// Clears the user data.
  Future<void> clearUser() async {
    await _storage.delete(key: _keyUserData);
  }

  /// Saves the pending user ID during signup.
  Future<void> savePendingUserId(String userId) async {
    await _storage.write(key: _keyPendingUserId, value: userId);
  }

  /// Reads the pending user ID.
  ///
  /// Returns null if the user ID is not found.
  Future<String?> readPendingUserId() => _storage.read(key: _keyPendingUserId);

  /// Clears the pending user ID.
  Future<void> clearPendingUserId() => _storage.delete(key: _keyPendingUserId);

  /// Saves the user ID from password reset request response.
  Future<void> saveResetUserId(String userId) async {
    await _storage.write(key: _keyResetUserId, value: userId);
  }

  /// Reads the user ID from password reset request response.
  ///
  /// Returns null if the user ID is not found.
  Future<String?> readResetUserId() => _storage.read(key: _keyResetUserId);

  /// Clears the user ID from password reset request response.
  Future<void> clearResetUserId() => _storage.delete(key: _keyResetUserId);

  /// Clears all the stored data.
  Future<void> clearAll() async {
    await clearTokens();
    await clearUser();
    await clearPendingUserId();
    await clearResetUserId();
  }
}
