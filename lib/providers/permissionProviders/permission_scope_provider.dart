import 'package:flutter/foundation.dart';

import '../../models/permissions/role_access_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The companies and locations records are visible for, as a staged add /
/// remove diff.
abstract class PermissionScopeProvider extends SafeChangeNotifier {
  @protected
  Future<ScopeOptions> fetchOptions();
  @protected
  Future<RoleScope> fetchCurrent();
  @protected
  Future<void> assign(List<int> companyIds, List<int> locationIds);
  @protected
  Future<void> remove(List<int> companyIds, List<int> locationIds);

  /// Never part of a removal: a person keeps their working company and
  /// location.
  Set<int> get protectedCompanyIds => const {};
  Set<int> get protectedLocationIds => const {};

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  ScopeOptions _options = const ScopeOptions();
  RoleScope _original = const RoleScope();
  Set<int> _companies = {};
  Set<int> _locations = {};
  String _search = '';
  bool _submitting = false;

  DataUiStatus get status => _status;
  String? get error => _error;
  bool get isSubmitting => _submitting;
  String get search => _search;

  bool isCompanySelected(int id) => _companies.contains(id);
  bool isLocationSelected(int id) => _locations.contains(id);
  bool wasCompanySelected(int id) => _original.companyIds.contains(id);
  bool wasLocationSelected(int id) => _original.locationIds.contains(id);

  int get selectedCompanyCount => _companies.length;
  int get selectedLocationCount => _locations.length;

  Set<int> get companiesToAdd => _companies.difference(_original.companyIds);
  Set<int> get companiesToRemove => _original.companyIds
      .difference(_companies)
      .difference(protectedCompanyIds);
  Set<int> get locationsToAdd => _locations.difference(_original.locationIds);
  Set<int> get locationsToRemove => _original.locationIds
      .difference(_locations)
      .difference(protectedLocationIds);

  int get changeCount =>
      companiesToAdd.length +
      companiesToRemove.length +
      locationsToAdd.length +
      locationsToRemove.length;

  bool _matches(String text) =>
      text.toLowerCase().contains(_search.trim().toLowerCase());

  List<ScopeCompany> get visibleCompanies => [
    for (final c in _options.companies)
      if (_matches(c.name)) c,
  ];

  /// Locations of the ticked companies, plus any ticked one outside them.
  List<ScopeLocation> get visibleLocations => [
    for (final l in _options.locations)
      if ((_companies.contains(l.companyId) || _locations.contains(l.id)) &&
          (_matches(l.name) || _matches(l.companyName)))
        l,
  ];

  Future<void> load() async {
    if (_status == DataUiStatus.loading) return;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();

    try {
      final results = await Future.wait<Object>([
        fetchOptions(),
        fetchCurrent(),
      ]);
      _options = results[0] as ScopeOptions;
      _original = results[1] as RoleScope;
      _companies = {..._original.companyIds};
      _locations = {..._original.locationIds};
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      // Stay on an error rather than two empty lists: empty reads as "no scope
      // set", and saving from there would be a guess.
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load data scope';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  void setSearch(String value) {
    if (value == _search) return;
    _search = value;
    _notify();
  }

  void toggleCompany(int id) {
    if (!_companies.remove(id)) {
      _companies.add(id);
    } else if (_companies.isEmpty) {
      // With no company ticked there is nothing a location could belong to.
      _locations.clear();
    }
    _notify();
  }

  void toggleLocation(int id) {
    if (!_locations.remove(id)) _locations.add(id);
    _notify();
  }

  void discard() {
    _companies = {..._original.companyIds};
    _locations = {..._original.locationIds};
    _notify();
  }

  Future<bool> apply() async {
    if (changeCount == 0 || _submitting) return false;
    final addCompanies = companiesToAdd.toList();
    final addLocations = locationsToAdd.toList();
    final removeCompanies = companiesToRemove.toList();
    final removeLocations = locationsToRemove.toList();
    _submitting = true;
    _notify();
    var success = false;
    try {
      if (addCompanies.isNotEmpty || addLocations.isNotEmpty) {
        await assign(addCompanies, addLocations);
      }
      if (removeCompanies.isNotEmpty || removeLocations.isNotEmpty) {
        await remove(removeCompanies, removeLocations);
      }
      success = true;
      CustomToast.showToast('Data scope updated', type: ToastType.success);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update data scope',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    // Reload either way, so the ticks show what the server actually holds.
    _submitting = false;
    await load();
    return success;
  }
}
