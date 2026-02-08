import 'package:flutter/material.dart';

import '../../models/feature_models.dart';
import '../../repositories/permissionsRepositories/check_permissions_repository.dart';
import '../../utils/api_exception.dart';

enum PermissionsStatus { initial, loading, loaded, error }

class PermissionsProvider extends ChangeNotifier {
  final CheckPermissionsRepository _repository;

  PermissionsStatus _status = PermissionsStatus.initial;
  List<PrimaryFeatureModel> _features = const [];
  List<PrimaryFeatureModel> _permittedFeatures = const [];
  String? _errorMessage;
  String? _loadedUserId;

  int _retryCount = 0;
  DateTime? _lastFailureAt;

  static const int _maxAutoRetries = 3;
  static const Duration _retryCooldown = Duration(seconds: 8);

  PermissionsProvider({required CheckPermissionsRepository repository}) : _repository = repository;

  PermissionsStatus get status => _status;

  List<PrimaryFeatureModel> get features => _features;

  String? get errorMessage => _errorMessage;

  String? get loadedUserId => _loadedUserId;

  int get retryCount => _retryCount;

  Future<void> ensureLoaded({required bool isSuperUser, required String userId, bool force = false}) async {
    if (isSuperUser) {
      _status = PermissionsStatus.loading;
      _errorMessage = null;
      _loadedUserId = userId;
      notifyListeners();

      try {
        final list = await _repository.buildAllFeatures();
        _features = list;
        _loadedUserId = userId;
        _retryCount = 0;
        _lastFailureAt = null;
        _status = PermissionsStatus.loaded;
        notifyListeners();
      } on ApiException catch (e) {
        _status = PermissionsStatus.error;
        _errorMessage = e.message ?? 'Failed to load permissions';
        _lastFailureAt = DateTime.now();

        final message = (e.message ?? '').toLowerCase();
        final nonRetryable = (e.statusCode == 404) || message.contains('user not found');
        if (nonRetryable) {
          _retryCount = _maxAutoRetries;
        } else {
          _retryCount = 1;
        }
        notifyListeners();
      } catch (_) {
        _status = PermissionsStatus.error;
        _errorMessage = 'Network error. Please check your connection and try again.';
        _lastFailureAt = DateTime.now();
        _retryCount = 1;
        notifyListeners();
      } finally {
        _status = PermissionsStatus.loaded;
        notifyListeners();
      }
      return;
    }

    final isSameUser = _loadedUserId == userId;

    if (!isSameUser) {
      _retryCount = 0;
      _lastFailureAt = null;
    }

    if (!force) {
      if (_status == PermissionsStatus.loading) return;
      if (_status == PermissionsStatus.loaded && _loadedUserId == userId) return;

      if (_status == PermissionsStatus.error && isSameUser) {
        if (_retryCount >= _maxAutoRetries) return;
        if (_lastFailureAt != null && DateTime.now().difference(_lastFailureAt!) < _retryCooldown) {
          return;
        }
      }
    }

    _status = PermissionsStatus.loading;
    _errorMessage = null;
    _loadedUserId = userId;
    notifyListeners();

    try {
      final list = await _repository.fetchAllFeaturePermissions(userId: userId);
      _features = list;
      _loadedUserId = userId;
      _retryCount = 0;
      _lastFailureAt = null;
      _status = PermissionsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _status = PermissionsStatus.error;
      _errorMessage = e.message ?? 'Failed to load permissions';
      _lastFailureAt = DateTime.now();

      final message = (e.message ?? '').toLowerCase();
      final nonRetryable = (e.statusCode == 404) || message.contains('user not found');
      if (nonRetryable) {
        _retryCount = _maxAutoRetries;
      } else {
        _retryCount = isSameUser ? (_retryCount + 1) : 1;
      }
      notifyListeners();
    } catch (_) {
      _status = PermissionsStatus.error;
      _errorMessage = 'Network error. Please check your connection and try again.';
      _lastFailureAt = DateTime.now();
      _retryCount = isSameUser ? (_retryCount + 1) : 1;
      notifyListeners();
    }
  }

  void clear() {
    _status = PermissionsStatus.initial;
    _features = const [];
    _errorMessage = null;
    _loadedUserId = null;
    _retryCount = 0;
    _lastFailureAt = null;
    notifyListeners();
  }
}
