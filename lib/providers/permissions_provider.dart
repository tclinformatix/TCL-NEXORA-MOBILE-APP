import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/utils/permission_registry.dart';

import '../models/feature_models.dart';
import '../models/permission_models.dart';
import '../utils/api_exception.dart';

enum PermissionsStatus { initial, loading, loaded, error }

class PermissionsProvider extends ChangeNotifier {
  final PermissionsRepository _repository;

  PermissionsStatus _featurePermissionsStatus = PermissionsStatus.initial;
  List<PrimaryFeatureModel> _features = const [];
  String? _featurePermissionsErrorMessage;
  String? _loadedUserId;

  final Map<String, bool> _featureViewCache = <String, bool>{};
  final Map<String, Map<String, bool>> _featureActionCache = <String, Map<String, bool>>{};
  String? _permissionCacheUserId;
  String? _permissionCacheCompanyId;

  bool _isSuperUser = false;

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

  bool _isSamePermissionScope({required String userId, String? companyId}) {
    return _permissionCacheUserId == userId && (_permissionCacheCompanyId ?? '') == (companyId ?? '');
  }

  void _resetPermissionCache({required String userId, String? companyId}) {
    _featureViewCache.clear();
    _featureActionCache.clear();
    _permissionCacheUserId = userId;
    _permissionCacheCompanyId = companyId;
  }

  void _cachePermissionResult(PermissionResult result) {
    final feature = result.feature;
    final action = result.action;
    final allowed = result.allowed;

    if (action == PermissionAction.view) {
      _featureViewCache[feature] = allowed;
    }

    final actionMap = _featureActionCache.putIfAbsent(feature, () => <String, bool>{});
    actionMap[action] = allowed;
  }

  bool? _getCachedPermission({required String feature, required String action}) {
    if (action == PermissionAction.view) {
      final cached = _featureViewCache[feature];
      if (cached != null) return cached;
    }

    final actionMap = _featureActionCache[feature];
    if (actionMap == null) return null;
    return actionMap[action];
  }

  List<String> _collectAllowedFeatureKeys(List<PrimaryFeatureModel> features) {
    final allowed = <String>[];
    for (final primary in features) {
      final primaryKey = primary.key;
      if (primaryKey != null && primaryKey.isNotEmpty && (primary.hasPermission ?? false)) {
        allowed.add(primaryKey);
      }
      final children = primary.children ?? const <SecondaryFeatureModel>[];
      for (final child in children) {
        final name = child.name;
        if (name != null && name.isNotEmpty && (child.hasPermission ?? false)) {
          allowed.add(name);
        }
      }
    }
    return allowed;
  }

  Future<void> _prefetchViewPermissions({
    required String userId,
    String? companyId,
    required List<PrimaryFeatureModel> features,
  }) async {
    final allowedFeatures = _collectAllowedFeatureKeys(features);
    if (allowedFeatures.isEmpty) return;

    final missing = allowedFeatures.where((f) => !_featureViewCache.containsKey(f)).toList(growable: false);
    if (missing.isEmpty) return;

    final requests = missing.map((f) => PermissionCheckRequest(f, PermissionAction.view)).toList(growable: false);
    final results = await _repository.bulkCheckPermissions(
      requests: requests,
      userId: userId,
      companyId: companyId,
    );
    for (final r in results) {
      _cachePermissionResult(r);
    }
  }

  Future<bool> checkPermission({
    required String feature,
    required String action,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async {
    if (!_isSamePermissionScope(userId: userId, companyId: companyId)) {
      _resetPermissionCache(userId: userId, companyId: companyId);
    }

    if (_isSuperUser && _loadedUserId == userId) {
      _cachePermissionResult(
        PermissionResult(
          feature: feature,
          action: action,
          allowed: true,
          companyId: companyId,
          details: PermissionResultDetails(
            source: 'superuser',
            roleName: null,
            permissionName: null,
            reason: null,
          ),
        ),
      );
      return true;
    }

    if (!forceRefresh) {
      final cached = _getCachedPermission(feature: feature, action: action);
      if (cached != null) return cached;
    }

    final result = await _repository.checkPermission(
      request: PermissionCheckRequest(feature, action),
      userId: userId,
      companyId: companyId,
    );
    _cachePermissionResult(result);
    return result.allowed;
  }

  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async {
    if (!_isSamePermissionScope(userId: userId, companyId: companyId)) {
      _resetPermissionCache(userId: userId, companyId: companyId);
    }

    if (_isSuperUser && _loadedUserId == userId) {
      final results = requests
          .map(
            (req) => PermissionResult(
              feature: req.feature,
              action: req.action,
              allowed: true,
              companyId: companyId,
              details: PermissionResultDetails(
                source: 'superuser',
                roleName: null,
                permissionName: null,
                reason: null,
              ),
            ),
          )
          .toList(growable: false);
      for (final r in results) {
        _cachePermissionResult(r);
      }
      return results;
    }

    final results = List<PermissionResult?>.filled(requests.length, null, growable: false);
    final List<PermissionCheckRequest> missing = <PermissionCheckRequest>[];
    final List<int> missingIndexes = <int>[];

    for (var i = 0; i < requests.length; i++) {
      final req = requests[i];

      if (!forceRefresh) {
        final cached = _getCachedPermission(feature: req.feature, action: req.action);
        if (cached != null) {
          results[i] = PermissionResult(
            feature: req.feature,
            action: req.action,
            allowed: cached,
            companyId: companyId,
            details: PermissionResultDetails(
              source: 'cache',
              roleName: null,
              permissionName: null,
              reason: null,
            ),
          );
          continue;
        }
      }

      missing.add(req);
      missingIndexes.add(i);
    }

    if (missing.isNotEmpty) {
      final fetched = await _repository.bulkCheckPermissions(
        requests: missing,
        userId: userId,
        companyId: companyId,
      );

      for (var i = 0; i < fetched.length && i < missingIndexes.length; i++) {
        final r = fetched[i];
        _cachePermissionResult(r);
        results[missingIndexes[i]] = r;
      }
    }

    return results.whereType<PermissionResult>().toList(growable: false);
  }

  Future<bool> hasAllPermissions({
    required String feature,
    required List<String> actions,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async {
    if (actions.isEmpty) return true;
    final requests = actions.map((a) => PermissionCheckRequest(feature, a)).toList(growable: false);
    final results = await bulkCheckPermissions(
      requests: requests,
      userId: userId,
      companyId: companyId,
      forceRefresh: forceRefresh,
    );
    for (final r in results) {
      if (!r.allowed) return false;
    }
    return true;
  }

  Future<void> ensureLoaded({required bool isSuperUser, required String userId, bool force = false}) async {
    _isSuperUser = isSuperUser;
    if (isSuperUser) {
      _featurePermissionsStatus = PermissionsStatus.loading;
      _featurePermissionsErrorMessage = null;
      _loadedUserId = userId;
      notifyListeners();

      try {
        final list = await _repository.buildAllFeatures();
        _features = list;
        _loadedUserId = userId;
        _resetPermissionCache(userId: userId, companyId: null);
        for (final feature in _collectAllowedFeatureKeys(list)) {
          _featureViewCache[feature] = true;
        }
        _featurePermissionsRetryCount = 0;
        _featurePermissionsLastFailureAt = null;
        _featurePermissionsStatus = PermissionsStatus.loaded;
        notifyListeners();
      } on ApiException catch (e) {
        _featurePermissionsStatus = PermissionsStatus.error;
        _featurePermissionsErrorMessage = e.message ?? 'Failed to load permissions';
        _featurePermissionsLastFailureAt = DateTime.now().toLocal();

        final message = (e.message ?? '').toLowerCase();
        final nonRetryable = (e.statusCode == 404) || message.contains('user not found');
        if (nonRetryable) {
          _featurePermissionsRetryCount = _maxAutoRetries;
        } else {
          _featurePermissionsRetryCount = 1;
        }
        notifyListeners();
      } catch (e) {
        _featurePermissionsStatus = PermissionsStatus.error;
        log(e.toString(), name: 'PermissionsProvider.ensureLoaded.superUser.error');
        _featurePermissionsErrorMessage = 'Network error. Please check your connection and try again.';
        _featurePermissionsLastFailureAt = DateTime.now();
        _featurePermissionsRetryCount = 1;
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
      // log(
      //   'Loaded permissions for $userId:'
      //     '${list.map((e) {
      //       return '\n${e.key}:${e.children?.map((e) => '\n\t${e.name}: ${e.hasPermission}').toList(growable: false)}';
      //   }).toList(growable: false)}',
      //   name: 'PermissionsProvider.ensureLoaded.success'
      // );
      _features = list;
      _loadedUserId = userId;
      _resetPermissionCache(userId: userId, companyId: null);
      await _prefetchViewPermissions(userId: userId, companyId: null, features: list);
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
    }
    catch (e) {
      _featurePermissionsStatus = PermissionsStatus.error;
      log(e.toString(), name: 'PermissionsProvider.ensureLoaded.error');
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
    _isSuperUser = false;
    _featureViewCache.clear();
    _featureActionCache.clear();
    _permissionCacheUserId = null;
    _permissionCacheCompanyId = null;
    _featurePermissionsRetryCount = 0;
    _featurePermissionsLastFailureAt = null;
    notifyListeners();
  }
}
