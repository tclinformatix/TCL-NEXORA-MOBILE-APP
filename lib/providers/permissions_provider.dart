import 'package:flutter/material.dart';
import 'package:nexora/repositories/permissions_repository.dart';

import '../models/feature_models.dart';
import '../utils/api_exception.dart';

enum PermissionsStatus { initial, loading, loaded, error }

class PermissionsProvider extends ChangeNotifier {
  final PermissionsRepository _repository;

  PermissionsStatus _featurePermissionsStatus = PermissionsStatus.initial;
  List<PrimaryFeatureModel> _features = const [];
  String? _featurePermissionsErrorMessage;
  String? _loadedUserId;

  int _featurePermissionsRetryCount = 0;
  DateTime? _featurePermissionsLastFailureAt;

  static const int _maxAutoRetries = 3;
  static const Duration _retryCooldown = Duration(seconds: 8);

  PermissionsProvider({required PermissionsRepository repository}) : _repository = repository;

  PermissionsStatus get featurePermissionsStatus => _featurePermissionsStatus;

  List<PrimaryFeatureModel> get features => _features;

  String? get featurePermissionsErrorMessage => _featurePermissionsErrorMessage;

  String? get loadedUserId => _loadedUserId;

  int get featurePermissionsRetryCount => _featurePermissionsRetryCount;

  Future<void> ensureLoaded({required bool isSuperUser, required String userId, bool force = false}) async {
    if (isSuperUser) {
      _featurePermissionsStatus = PermissionsStatus.loading;
      _featurePermissionsErrorMessage = null;
      _loadedUserId = userId;
      notifyListeners();

      try {
        final list = await _repository.buildAllFeatures();
        _features = list;
        _loadedUserId = userId;
        _featurePermissionsRetryCount = 0;
        _featurePermissionsLastFailureAt = null;
        _featurePermissionsStatus = PermissionsStatus.loaded;
        notifyListeners();
      } on ApiException catch (e) {
        _featurePermissionsStatus = PermissionsStatus.error;
        _featurePermissionsErrorMessage = e.message ?? 'Failed to load permissions';
        _featurePermissionsLastFailureAt = DateTime.now();

        final message = (e.message ?? '').toLowerCase();
        final nonRetryable = (e.statusCode == 404) || message.contains('user not found');
        if (nonRetryable) {
          _featurePermissionsRetryCount = _maxAutoRetries;
        } else {
          _featurePermissionsRetryCount = 1;
        }
        notifyListeners();
      } catch (_) {
        _featurePermissionsStatus = PermissionsStatus.error;
        _featurePermissionsErrorMessage = 'Network error. Please check your connection and try again.';
        _featurePermissionsLastFailureAt = DateTime.now();
        _featurePermissionsRetryCount = 1;
        notifyListeners();
      } finally {
        _featurePermissionsStatus = PermissionsStatus.loaded;
        notifyListeners();
      }
      return;
    }

    final isSameUser = _loadedUserId == userId;

    if (!isSameUser) {
      _featurePermissionsRetryCount = 0;
      _featurePermissionsLastFailureAt = null;
    }

    if (!force) {
      if (_featurePermissionsStatus == PermissionsStatus.loading) return;
      if (_featurePermissionsStatus == PermissionsStatus.loaded && _loadedUserId == userId) return;

      if (_featurePermissionsStatus == PermissionsStatus.error && isSameUser) {
        if (_featurePermissionsRetryCount >= _maxAutoRetries) return;
        if (_featurePermissionsLastFailureAt != null && DateTime.now().difference(_featurePermissionsLastFailureAt!) < _retryCooldown) {
          return;
        }
      }
    }

    _featurePermissionsStatus = PermissionsStatus.loading;
    _featurePermissionsErrorMessage = null;
    _loadedUserId = userId;
    notifyListeners();

    try {
      final list = await _repository.fetchAllFeaturePermissions(userId: userId);
      _features = list;
      _loadedUserId = userId;
      _featurePermissionsRetryCount = 0;
      _featurePermissionsLastFailureAt = null;
      _featurePermissionsStatus = PermissionsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _featurePermissionsStatus = PermissionsStatus.error;
      _featurePermissionsErrorMessage = e.message ?? 'Failed to load permissions';
      _featurePermissionsLastFailureAt = DateTime.now();

      final message = (e.message ?? '').toLowerCase();
      final nonRetryable = (e.statusCode == 404) || message.contains('user not found');
      if (nonRetryable) {
        _featurePermissionsRetryCount = _maxAutoRetries;
      } else {
        _featurePermissionsRetryCount = isSameUser ? (_featurePermissionsRetryCount + 1) : 1;
      }
      notifyListeners();
    } catch (_) {
      _featurePermissionsStatus = PermissionsStatus.error;
      _featurePermissionsErrorMessage = 'Network error. Please check your connection and try again.';
      _featurePermissionsLastFailureAt = DateTime.now();
      _featurePermissionsRetryCount = isSameUser ? (_featurePermissionsRetryCount + 1) : 1;
      notifyListeners();
    }
  }

  void clear() {
    _featurePermissionsStatus = PermissionsStatus.initial;
    _features = const [];
    _featurePermissionsErrorMessage = null;
    _loadedUserId = null;
    _featurePermissionsRetryCount = 0;
    _featurePermissionsLastFailureAt = null;
    notifyListeners();
  }
}
