import 'package:flutter/material.dart';

enum AuthStatus { authenticated, unauthenticated, authenticating, initial }

class AuthProvider extends ChangeNotifier {
  AuthStatus _status = AuthStatus.initial;
  String? _user;

  AuthStatus get status => _status;
  String? get user => _user;

  bool get isAuthenticated => _status == AuthStatus.authenticated;

  Future<void> checkAuth() async {
    // Simulate checking local storage/session
    await Future.delayed(const Duration(seconds: 2));
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<bool> signIn(String email, String password) async {
    _status = AuthStatus.authenticating;
    notifyListeners();

    // Simulate API call
    await Future.delayed(const Duration(seconds: 2));

    if (email.isNotEmpty && password.length >= 6) {
      _user = email;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    }

    _status = AuthStatus.unauthenticated;
    notifyListeners();
    return false;
  }

  Future<bool> signUp(String email, String password) async {
    _status = AuthStatus.authenticating;
    notifyListeners();

    // Simulate API call
    await Future.delayed(const Duration(seconds: 2));

    if (email.isNotEmpty && password.length >= 6) {
      _user = email;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    }

    _status = AuthStatus.unauthenticated;
    notifyListeners();
    return false;
  }

  Future<void> signOut() async {
    _status = AuthStatus.unauthenticated;
    _user = null;
    notifyListeners();
  }
}
