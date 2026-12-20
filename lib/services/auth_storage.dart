import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user_model.dart';
import '../utils/custom_debug_print.dart';

/// AuthStorage class for storing and retrieving authentication data.
///
/// It uses [FlutterSecureStorage] to store and retrieve data securely.
/// The data is stored in the device's secure storage.
///
/// That storage can fail (a Linux desktop with no keyring running, a key store
/// the system has reset). Such a failure never reaches the caller: a read
/// answers null, a write or delete is logged and the app goes on.
class AuthStorage {
  static const _keyAccessToken = 'access_token';
  static const _keyRefreshToken = 'refresh_token';
  static const _keyUserData = 'user_data';
  static const _keyPendingUserId = 'pending_user_id';
  static const _keyResetUserId = 'reset_user_id';

  final FlutterSecureStorage _storage;

  AuthStorage({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  /// The session's tokens once known, so a request does not go to the key store
  /// for them, and a session outlives a key store that cannot keep it.
  String? _accessToken;
  String? _refreshToken;

  /// Counts the sign-ins and sign-outs, so a slow read can tell it is stale.
  int _session = 0;

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } on Object catch (error) {
      customDebugPrint('AuthStorage could not read $key: $error');
      return null;
    }
  }

  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on Object catch (error) {
      customDebugPrint('AuthStorage could not write $key: $error');
    }
  }

  Future<void> _delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on Object catch (error) {
      customDebugPrint('AuthStorage could not delete $key: $error');
    }
  }

  /// Saves the access and refresh tokens.
  Future<void> saveTokens(AuthTokens tokens) async {
    _session++;
    _accessToken = tokens.access;
    _refreshToken = tokens.refresh;
    await _write(_keyAccessToken, tokens.access);
    await _write(_keyRefreshToken, tokens.refresh);
  }

  /// Reads the access token.
  ///
  /// Returns null if the token is not found.
  Future<String?> readAccessToken() async {
    final known = _accessToken;
    if (known != null) return known;
    final session = _session;
    final stored = await _read(_keyAccessToken);
    // A sign-in or sign-out that happened meanwhile is newer than what was read.
    if (session != _session) return _accessToken;
    return _accessToken = stored;
  }

  /// Reads the refresh token.
  ///
  /// Returns null if the token is not found.
  Future<String?> readRefreshToken() async {
    try {
      return await readRefreshTokenOrThrow();
    } on Object catch (error) {
      customDebugPrint('AuthStorage could not read the refresh token: $error');
      return null;
    }
  }

  /// As [readRefreshToken], but a storage failure is thrown: for the caller
  /// that ends the session when there is no token, which "cannot tell" is not.
  Future<String?> readRefreshTokenOrThrow() async =>
      _refreshToken ?? await _storage.read(key: _keyRefreshToken);

  /// Clears the access and refresh tokens.
  Future<void> clearTokens() async {
    _session++;
    _accessToken = null;
    _refreshToken = null;
    await _delete(_keyAccessToken);
    await _delete(_keyRefreshToken);
  }

  /// Saves the user data.
  Future<void> saveUser(User user) async {
    await _write(_keyUserData, jsonEncode(user.toJson()));
  }

  /// Reads the user data.
  ///
  /// Returns null if the user data is not found.
  Future<User?> readUser() async {
    final raw = await _read(_keyUserData);
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return User.fromJson(decoded);
  }

  /// Clears the user data.
  Future<void> clearUser() async {
    await _delete(_keyUserData);
  }

  /// Saves the pending user ID during signup.
  Future<void> savePendingUserId(String userId) async {
    await _write(_keyPendingUserId, userId);
  }

  /// Reads the pending user ID.
  ///
  /// Returns null if the user ID is not found.
  Future<String?> readPendingUserId() => _read(_keyPendingUserId);

  /// Clears the pending user ID.
  Future<void> clearPendingUserId() => _delete(_keyPendingUserId);

  /// Saves the user ID from password reset request response.
  Future<void> saveResetUserId(String userId) async {
    await _write(_keyResetUserId, userId);
  }

  /// Reads the user ID from password reset request response.
  ///
  /// Returns null if the user ID is not found.
  Future<String?> readResetUserId() => _read(_keyResetUserId);

  /// Clears the user ID from password reset request response.
  Future<void> clearResetUserId() => _delete(_keyResetUserId);

  /// Clears all the stored data.
  Future<void> clearAll() async {
    await clearTokens();
    await clearUser();
    await clearPendingUserId();
    await clearResetUserId();
  }
}
