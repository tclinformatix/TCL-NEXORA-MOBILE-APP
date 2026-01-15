import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../repositories/auth_repository.dart';
import '../utils/api_exception.dart';

/// Enum for all the possible authentication states.
enum AuthStatus { authenticated, unauthenticated, authenticating, initial }

/// The authentication provider class.
///
/// It is used to manage the authentication state of the user.
class AuthProvider extends ChangeNotifier {
  final AuthRepository _authRepository;

  AuthStatus _status = AuthStatus.initial;
  User? _user;
  String? _errorMessage;
  Map<String, dynamic>? _fieldErrors = {};

  String? _infoMessage;

  AuthProvider({required AuthRepository authRepository}) : _authRepository = authRepository;

  AuthStatus get status => _status;

  User? get currentUser => _user;

  String? get user => _user?.username.isNotEmpty == true
      ? _user!.username
      : (_user?.email);

  String? get errorMessage => _errorMessage;

  Map<String, dynamic>? get fieldErrors => _fieldErrors;

  String? get infoMessage => _infoMessage;

  bool get isAuthenticated => _status == AuthStatus.authenticated;

  void clearFieldErrors() {
    _fieldErrors = {};
    notifyListeners();
  }

  /// The function that checks if a user is already authenticated and logged in.
  Future<void> checkAuth() async {
    _errorMessage = null;
    _infoMessage = null;

    final hasToken = await _authRepository.hasAccessToken();
    final cachedUser = await _authRepository.getCachedUser();

    if (hasToken && cachedUser != null) {
      _user = cachedUser;
      _status = AuthStatus.authenticated;
    } else {
      _user = null;
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  /// The function that handles the sign-in process.
  Future<bool> signIn(String email, String password) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _fieldErrors = {};
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.signIn(
        identifier: email,
        password: password,
      );
      _user = result.user;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _fieldErrors = e.details ?? {};
      _errorMessage = e.message;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Network error. Please check your connection and try again.';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  /// The function that handles the sign-up process.
  Future<bool> signUp(String email, String password, String passwordConfirm) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _fieldErrors = {};
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.signUp(
        employeeIdOrEmail: email,
        password: password,
        passwordConfirm: passwordConfirm,
      );
      _infoMessage = result.message;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.details != null && e.details!.isNotEmpty ? e.details?.map((key, value) {
        return MapEntry(key, value is List ? value[0] : value);
      }) : {};
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Network error. Please check your connection and try again.';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<bool> requestPasswordReset(String identifier) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _fieldErrors = {};
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.requestPasswordReset(identifier: identifier);
      _infoMessage = result.message;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.details ?? {};
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Network error. Please check your connection and try again.';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  /// The function that handles the sign-out process.
  Future<void> signOut() async {
    await _authRepository.signOut();
    _status = AuthStatus.unauthenticated;
    _user = null;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }
}
