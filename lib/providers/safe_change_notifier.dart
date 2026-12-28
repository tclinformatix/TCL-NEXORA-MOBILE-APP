import 'package:flutter/foundation.dart';

/// The base of every provider and controller in the app.
///
/// Signing out, chosen or forced (an expired session), disposes every provider
/// (see `SessionScope`) while requests they started may still be on their way.
/// Whatever answer then arrives must not call [notifyListeners] on a disposed
/// notifier, which throws "used after being disposed". Here it is ignored: there
/// is nobody left to tell.
///
/// Extend this instead of [ChangeNotifier]; a provider needs no guard of its own.
/// Code that carries on after an `await` and does more than notify can check
/// [isDisposed].
class SafeChangeNotifier extends ChangeNotifier {
  bool _isDisposed = false;

  /// Whether [dispose] has been called, so the answer to a request still in
  /// flight can be dropped.
  bool get isDisposed => _isDisposed;

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
