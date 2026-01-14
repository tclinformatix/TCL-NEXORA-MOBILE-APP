import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user_model.dart';

class AuthStorage {
  static const _keyAccessToken = 'access_token';
  static const _keyRefreshToken = 'refresh_token';
  static const _keyUserData = 'user_data';
  static const _keyPendingUserId = 'pending_user_id';
  static const _keyResetUserId = 'reset_user_id';

  final FlutterSecureStorage _storage;

  AuthStorage({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  Future<void> saveTokens(AuthTokens tokens) async {
    await _storage.write(key: _keyAccessToken, value: tokens.access);
    await _storage.write(key: _keyRefreshToken, value: tokens.refresh);
  }

  Future<String?> readAccessToken() => _storage.read(key: _keyAccessToken);

  Future<String?> readRefreshToken() => _storage.read(key: _keyRefreshToken);

  Future<void> clearTokens() async {
    await _storage.delete(key: _keyAccessToken);
    await _storage.delete(key: _keyRefreshToken);
  }

  Future<void> saveUser(User user) async {
    await _storage.write(key: _keyUserData, value: jsonEncode(user.toJson()));
  }

  Future<User?> readUser() async {
    final raw = await _storage.read(key: _keyUserData);
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return User.fromJson(decoded);
  }

  Future<void> clearUser() async {
    await _storage.delete(key: _keyUserData);
  }

  Future<void> savePendingUserId(String userId) async {
    await _storage.write(key: _keyPendingUserId, value: userId);
  }

  Future<String?> readPendingUserId() => _storage.read(key: _keyPendingUserId);

  Future<void> clearPendingUserId() => _storage.delete(key: _keyPendingUserId);

  Future<void> saveResetUserId(String userId) async {
    await _storage.write(key: _keyResetUserId, value: userId);
  }

  Future<String?> readResetUserId() => _storage.read(key: _keyResetUserId);

  Future<void> clearResetUserId() => _storage.delete(key: _keyResetUserId);

  Future<void> clearAll() async {
    await clearTokens();
    await clearUser();
    await clearPendingUserId();
    await clearResetUserId();
  }
}
