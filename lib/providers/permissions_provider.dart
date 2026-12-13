import 'dart:async';
import 'dart:developer';
import 'dart:math' show Random;

import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/utils/permission_registry.dart';

import '../models/feature_models.dart';
import '../models/permission_models.dart';
import '../utils/api_exception.dart';
import '../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';
import '../utils/error_message.dart';
import '../widgets/general/show_toast_message.dart';

class PermissionsProvider extends SafeChangeNotifier {
  final PermissionsRepository _repository;

  DataUiStatus _featureDataUiStatus = DataUiStatus.initial;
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

  PermissionsProvider({
    required PermissionsRepository repository,
    DateTime Function()? clock,
    Duration? refreshDelay,
  }) : _repository = repository,
       _clock = clock ?? DateTime.now,
       _fixedRefreshDelay = refreshDelay;

  // ── Live sync ──────────────────────────────────────────────────────────────
  //
  // The server pushes its permission version over a WebSocket
  // (`LiveSocket`). While that channel works and the cached
  // answers belong to the version it last reported, they are the truth:
  // `forceRefresh` checks are served from the cache and opening a screen asks
  // the server nothing. A new version re-reads everything cached, in the
  // background. Without the channel the provider behaves as if this didn't
  // exist.

  /// A grant with a start or end date takes effect without any write, so no
  /// version is pushed for it; answers older than this are read again. The
  /// server's own cache has the same backstop.
  static const Duration _trustFor = Duration(minutes: 15);
  static const Duration _refreshRetry = Duration(seconds: 15);

  final DateTime Function() _clock;
  final Duration? _fixedRefreshDelay;

  /// The server's version as last pushed; null while the channel is down.
  int? _liveVersion;

  /// The version the cached answers were read at, and when.
  int? _syncedVersion;
  DateTime? _syncedAt;

  /// Bumped when the version moves, so an answer already on its way is not
  /// cached over a newer one.
  int _generation = 0;

  Timer? _refreshTimer;
  bool _isRefreshing = false;

  int _revision = 0;
  Set<String> _changed = const {};
  int _querySequence = 0;
  final Map<String, int> _queriedAt = <String, int>{};

  bool get isLive => _liveVersion != null;

  bool get _isExpired {
    final at = _syncedAt;
    return at == null || _clock().difference(at) >= _trustFor;
  }

  bool get _isCurrent => isLive && _syncedVersion == _liveVersion && !_isExpired;

  /// Counts the times a live refresh found that answers had changed.
  int get revision => _revision;

  /// A point in the sequence of permission questions, for [changeAffects].
  int get queryMark => _querySequence;

  /// Whether the latest change touched anything asked about since [mark], i.e.
  /// whether a screen opened then has something to redraw.
  bool changeAffects(int mark) => _changed.any((key) => (_queriedAt[key] ?? 0) > mark);

  static String _pairKey(String feature, String action) => '$feature:$action';

  void _markQueried(String feature, String action) {
    _queriedAt[_pairKey(feature, action)] = ++_querySequence;
  }

  /// The channel reported [version]: on connecting, and on every change.
  void applyPermissionVersion(int version) {
    if (_liveVersion != null && _liveVersion != version) _generation++;
    _liveVersion = version;
    if (_syncedVersion == version && !_isExpired) return;
    _scheduleRefresh();
  }

  /// The channel is gone: changes would be missed, so ask the server again.
  void endLiveSync() {
    _liveVersion = null;
    _refreshTimer?.cancel();
  }

  void _scheduleRefresh([Duration? delay]) {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(
      // A short random wait: one edit can push several versions, and every
      // phone hears of it at the same moment.
      delay ??
          _fixedRefreshDelay ??
          Duration(milliseconds: 300 + Random().nextInt(700)),
      () => unawaited(_refreshFromServer()),
    );
  }

  /// Reads the feature list and every cached answer again without leaving the
  /// loaded state, so the screens on show stay up.
  Future<void> _refreshFromServer() async {
    final version = _liveVersion;
    if (version == null || _isRefreshing) return;

    final userId = _loadedUserId;
    if (_isSuperUser) {
      _syncedVersion = version;
      _syncedAt = _clock();
      return;
    }
    // Nothing loaded yet: the load itself compares versions when it ends.
    if (userId == null || _featureDataUiStatus != DataUiStatus.loaded) return;

    _isRefreshing = true;
    var failed = false;
    try {
      final features = await _repository.fetchAllFeaturePermissions(userId: userId);
      final pairs = <String, PermissionCheckRequest>{
        for (final feature in _collectAllowedFeatureKeys(features))
          _pairKey(feature, PermissionAction.view): PermissionCheckRequest(
            feature,
            PermissionAction.view,
          ),
        for (final entry in _featureActionCache.entries)
          for (final action in entry.value.keys)
            _pairKey(entry.key, action): PermissionCheckRequest(entry.key, action),
      };
      final results = pairs.isEmpty
          ? const <PermissionResult>[]
          : await _repository.bulkCheckPermissions(
              requests: pairs.values.toList(growable: false),
              userId: userId,
              companyId: _permissionCacheCompanyId,
            );
      // Signed out, or someone else signed in, meanwhile.
      if (_loadedUserId != userId) return;

      final changed = <String>{};
      for (final result in results) {
        final before = _getCachedPermission(feature: result.feature, action: result.action);
        if (before != null && before != result.allowed) {
          changed.add(_pairKey(result.feature, result.action));
        }
        _cachePermissionResult(result);
      }
      _features = features;
      _syncedVersion = version;
      _syncedAt = _clock();
      if (changed.isNotEmpty) {
        _changed = changed;
        _revision++;
      }
      notifyListeners();
    } catch (e) {
      // The answers already held stay; until this succeeds they aren't
      // trusted, so screens go on asking the server.
      failed = true;
      log(e.toString(), name: 'PermissionsProvider.refreshFromServer');
    } finally {
      _isRefreshing = false;
    }

    if (_liveVersion == null) return;
    if (failed) {
      _scheduleRefresh(_refreshRetry);
    } else if (_liveVersion != _syncedVersion) {
      _scheduleRefresh();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  DataUiStatus get featureDataUiStatus => _featureDataUiStatus;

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

  /// The answer already known for a pair, without asking: null when it has
  /// not been asked yet. For controls that should not pop in after a request.
  bool? cachedPermission({required String feature, required String action}) {
    if (_isSuperUser) return true;
    return _getCachedPermission(feature: feature, action: action);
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

  /// Asks HRM's `permission-check/check-permission/`, which only answers
  /// signed sibling services (ERP, Nexora AI). With a user's token it refuses,
  /// so for anyone but a superuser this throws. Use [bulkCheckPermissions].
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

    _markQueried(feature, action);
    if (!forceRefresh || _isCurrent) {
      final cached = _getCachedPermission(feature: feature, action: action);
      if (cached != null) return cached;
    }

    final generation = _generation;
    final PermissionResult result;
    try {
      result = await _repository.checkPermission(
        request: PermissionCheckRequest(feature, action),
        userId: userId,
        companyId: companyId,
      );
    } catch (error) {
      _checkFailed(error);
      return false;
    }
    _lastCheckError = null;
    if (generation == _generation) _cachePermissionResult(result);
    return result.allowed;
  }

  String? _lastCheckError;

  /// Why the last permission check could not be answered, until one is.
  ///
  /// A check that fails is a denial, never cached: the page shows what it
  /// shows to someone without access, and asks again when next opened.
  String? get lastCheckError => _lastCheckError;

  void _checkFailed(Object error) {
    _lastCheckError = describeError(
      error,
      fallback: 'Could not check your permissions.',
    );
    log(error.toString(), name: 'PermissionsProvider.checkFailed');
    CustomToast.showToast(_lastCheckError!, type: ToastType.error);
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
      _markQueried(req.feature, req.action);

      if (!forceRefresh || _isCurrent) {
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
      final generation = _generation;
      List<PermissionResult> fetched;
      try {
        fetched = await _repository.bulkCheckPermissions(
          requests: missing,
          userId: userId,
          companyId: companyId,
        );
        _lastCheckError = null;
      } catch (error) {
        // Unanswered checks deny, uncached, so the page still loads what the
        // user may see and the next open asks again.
        _checkFailed(error);
        for (final i in missingIndexes) {
          final req = requests[i];
          results[i] = PermissionResult(
            feature: req.feature,
            action: req.action,
            allowed: false,
            companyId: companyId,
            details: PermissionResultDetails(
              source: 'unavailable',
              roleName: null,
              permissionName: null,
              reason: _lastCheckError,
            ),
          );
        }
        return results.whereType<PermissionResult>().toList(growable: false);
      }

      for (var i = 0; i < fetched.length && i < missingIndexes.length; i++) {
        final r = fetched[i];
        if (generation == _generation) _cachePermissionResult(r);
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

    // Every screen asks for a reload as it opens. With nothing that could have
    // changed unnoticed, what is loaded stands.
    if (force &&
        _featureDataUiStatus == DataUiStatus.loaded &&
        _loadedUserId == userId &&
        (isSuperUser || isLive)) {
      if (!isSuperUser && !_isCurrent) _scheduleRefresh();
      return;
    }

    if (isSuperUser) {
      _featureDataUiStatus = DataUiStatus.loading;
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
        _featureDataUiStatus = DataUiStatus.loaded;
        notifyListeners();
      } on ApiException catch (e) {
        _featureDataUiStatus = DataUiStatus.error;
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
        _featureDataUiStatus = DataUiStatus.error;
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
      if (_featureDataUiStatus == DataUiStatus.loading) return;
      if (_featureDataUiStatus == DataUiStatus.loaded && _loadedUserId == userId) return;

      if (_featureDataUiStatus == DataUiStatus.error && isSameUser) {
        if (_featurePermissionsRetryCount >= _maxAutoRetries) return;
        if (_featurePermissionsLastFailureAt != null && DateTime.now().difference(_featurePermissionsLastFailureAt!) < _retryCooldown) {
          return;
        }
      }
    }

    _featureDataUiStatus = DataUiStatus.loading;
    _featurePermissionsErrorMessage = null;
    _loadedUserId = userId;
    notifyListeners();

    final versionAtStart = _liveVersion;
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
      _featureDataUiStatus = DataUiStatus.loaded;
      _syncedVersion = versionAtStart;
      _syncedAt = _clock();
      if (isLive && _liveVersion != versionAtStart) _scheduleRefresh();
      notifyListeners();
    } on ApiException catch (e) {
      _featureDataUiStatus = DataUiStatus.error;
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
      _featureDataUiStatus = DataUiStatus.error;
      log(e.toString(), name: 'PermissionsProvider.ensureLoaded.error');
      _featurePermissionsErrorMessage = 'Network error. Please check your connection and try again.';
      _featurePermissionsLastFailureAt = DateTime.now();
      _featurePermissionsRetryCount = isSameUser ? (_featurePermissionsRetryCount + 1) : 1;
      notifyListeners();
    }
  }

  void clear() {
    _featureDataUiStatus = DataUiStatus.initial;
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
    endLiveSync();
    _syncedVersion = null;
    _syncedAt = null;
    _changed = const {};
    _queriedAt.clear();
    notifyListeners();
  }
}
