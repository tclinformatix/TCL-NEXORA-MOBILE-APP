import 'package:flutter/material.dart';

/// Enum for all the possible authentication states.
enum AuthStatus { authenticated, unauthenticated, authenticating, initial }

/// The authentication provider class.
///
/// It is used to manage the authentication state of the user.
class AuthProvider extends ChangeNotifier {
  AuthStatus _status = AuthStatus.initial;
  String? _user;

  AuthStatus get status => _status;
  String? get user => _user;

  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// The function that checks if a user is already authenticated and logged in.
  Future<void> checkAuth() async {
    // Simulate checking local storage/session
    await Future.delayed(const Duration(milliseconds: 500));
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  /// The function that handles the sign-in process.
  Future<bool> signIn(String email, String password) async {
    _status = AuthStatus.authenticating;
    notifyListeners();

    // Simulate API call
    await Future.delayed(const Duration(seconds: 2));

    try {
      _user = email;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    }
    catch(e) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  /// The function that handles the sign-up process.
  Future<bool> signUp(String email, String password) async {
    _status = AuthStatus.authenticating;
    notifyListeners();

    // Simulate API call
    await Future.delayed(const Duration(seconds: 2));

    try {
      _user = email;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    }
    catch(e) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  /// The function that handles the sign-out process.
  Future<void> signOut() async {
    _status = AuthStatus.unauthenticated;
    _user = null;
    notifyListeners();
  }
}
