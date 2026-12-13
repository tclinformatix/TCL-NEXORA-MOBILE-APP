import 'dart:async';
import 'dart:developer';


import '../../models/user_model.dart';
import '../../repositories/auth_repository.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/session_scope.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Enum for all the possible authentication states.
enum AuthStatus { authenticated, unauthenticated, authenticating, initial }

/// The authentication provider class.
///
/// It is used to manage the authentication state of the user.
class AuthProvider extends SafeChangeNotifier {
  final AuthRepository _authRepository;
  final ApiService _apiService;
  late final StreamSubscription<void> _forcedLogoutSub;

  AuthStatus _status = AuthStatus.initial;
  User? _user;
  String? _errorMessage;
  Map<String, dynamic>? _fieldErrors = {};

  String? _infoMessage;
  String? _pendingUserId;

  /// Set by a sign-in on the default password: what changes it. Held in memory
  /// only, so closing the app means signing in again.
  String? _passwordChangeToken;

  AuthProvider({required AuthRepository authRepository, required ApiService apiService})
      : _authRepository = authRepository,
        _apiService = apiService {
    _forcedLogoutSub = _apiService.onForcedLogout.listen((_) {
      _resetAuthState();
      // Every provider, this one included, and the navigator start over.
      SessionScope.restart();
    });
  }

  @override
  void dispose() {
    _forcedLogoutSub.cancel();
    super.dispose();
  }

  AuthStatus get status => _status;

  User? get currentUser => _user;

  String? get userName => _user?.username.isNotEmpty == true
      ? _user!.username
      : (_user?.email);

  String? get errorMessage => _errorMessage;

  Map<String, dynamic>? get fieldErrors => _fieldErrors;

  String? get infoMessage => _infoMessage;

  String? get pendingUserId => _pendingUserId;

  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// The password has to be changed before the user can be signed in
  /// ([changeDefaultPassword]).
  bool get passwordChangeRequired => _passwordChangeToken != null;

  /// Gives up on a required password change; signing in again starts it over.
  void cancelPasswordChange() => _passwordChangeToken = null;

  void _resetAuthState() {
    _status = AuthStatus.unauthenticated;
    _user = null;
    _errorMessage = null;
    _infoMessage = null;
    _pendingUserId = null;
    _passwordChangeToken = null;
    _fieldErrors = {};
    notifyListeners();
  }

  /// Clears all the field specific errors.
  void clearFieldErrors() {
    _fieldErrors = {};
    notifyListeners();
  }

  /// Loads the pending user ID from the storage.
  Future<void> loadPendingUserId() async {
    _pendingUserId = await _authRepository.getPendingUserId();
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
  ///
  /// It takes the email and password as parameters.
  /// If the sign-in is successful, it saves the tokens and user data in the storage.
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<bool> signIn(String email, String password) async {
    _passwordChangeToken = null;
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
    } on PasswordChangeRequiredException catch (e) {
      _passwordChangeToken = e.token;
      _infoMessage = e.message;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    } on ApiException catch (e) {
      _fieldErrors = e.details ?? {};
      _errorMessage = e.message;
      if (e.details != null && e.details!['user_id'] is String) {
        _pendingUserId = e.details!['user_id'] as String;
      }
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
    catch (e) {
      log(e.toString(), name: 'AuthProvider.signIn.Exception');
      _errorMessage = 'Network error. Please check your connection and try again.';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  /// The function that handles the sign-up process.
  ///
  /// It takes the email, password, and password confirmation as parameters.
  /// If the sign-up is successful, it saves the user ID in the pending user ID storage.
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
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
      _pendingUserId = result.userId;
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

  /// The function that handles the email verification process.
  ///
  /// It takes the user ID and the verification code as parameters.
  /// If the verification is successful, the user is signed in as [currentUser].
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<bool> verifyEmail({required String userId, required String verificationCode}) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _fieldErrors = {};
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.verifyEmail(
        userId: userId,
        verificationCode: verificationCode,
      );

      _user = result.user;
      _infoMessage = result.message;
      _pendingUserId = null;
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

  /// The function that handles the resend verification code process.
  ///
  /// It takes the user ID as a parameter.
  /// If the resend is successful, it shows a success message,
  /// and sets the authentication status to [AuthStatus.unauthenticated].
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
  Future<bool> resendVerification({required String userId}) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _fieldErrors = {};
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.resendVerification(userId: userId);
      _infoMessage = result.message;
      _status = AuthStatus.unauthenticated;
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

  /// The function that handles the password reset request process.
  ///
  /// It takes the identifier as a parameter.
  /// If the request is successful, it shows a success message,
  /// and sets the authentication status to [AuthStatus.unauthenticated].
  /// Otherwise, it throws an [ApiException] with the appropriate error message.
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

  /// Replaces the default password after [signIn] asked for it, which signs the
  /// user in. A lapsed token (ten minutes) ends [passwordChangeRequired].
  Future<bool> changeDefaultPassword({
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    final token = _passwordChangeToken;
    if (token == null) {
      _errorMessage = 'Your sign-in has expired. Please sign in again.';
      notifyListeners();
      return false;
    }
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _fieldErrors = {};
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.changeDefaultPassword(
        token: token,
        currentPassword: currentPassword,
        newPassword: newPassword,
        confirmNewPassword: confirmNewPassword,
      );
      _passwordChangeToken = null;
      _user = result.user;
      _infoMessage = result.message;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) _passwordChangeToken = null;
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

  /// The function that handles the change-password process for an already
  /// authenticated user.
  ///
  /// Reuses [AuthStatus.authenticating] as the in-flight state, returning to
  /// [AuthStatus.authenticated] once the request settles either way, since
  /// the user's session remains active regardless of the outcome.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _fieldErrors = {};
    _infoMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        confirmNewPassword: confirmNewPassword,
      );
      _user = result.user ?? _user;
      _infoMessage = result.message;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.details ?? {};
      _status = AuthStatus.authenticated;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Network error. Please check your connection and try again.';
      _status = AuthStatus.authenticated;
      notifyListeners();
      return false;
    }
  }

  /// The function that handles the sign-out process.
  ///
  /// It clears the tokens and user data from the storage.
  /// It also sets the authentication status to [AuthStatus.unauthenticated].
  /// And resets [_errorMessage], [infoMessage], and [_pendingUserId] to `null`.
  Future<void> signOut() async {
    await _authRepository.signOut();
    _resetAuthState();
    SessionScope.restart();
  }
}
