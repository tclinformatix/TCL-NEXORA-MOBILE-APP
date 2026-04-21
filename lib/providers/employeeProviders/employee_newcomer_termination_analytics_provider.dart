import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../repositories/employeeRepositories/employee_list_repository.dart';
import '../../utils/api_exception.dart';

enum EmployeeAnalyticsStatus { initial, loading, loaded, error }

class EmployeeNewcomerTerminationAnalyticsProvider extends ChangeNotifier {
  final EmployeeListRepository _employeeRepository;

  EmployeeAnalyticsStatus _analyticsStatus = EmployeeAnalyticsStatus.initial;
  DateTime? _analyticsStartDate = DateTime.now().toLocal();
  DateTime? _analyticsEndDate = DateTime.now().toLocal();

  int? _analyticsCompanyId;
  int? _analyticsLocationId;

  final Map<String, bool> _analyticsEmployeeStatusFilters = {
    'Active': false,
    'Inactive': false,
    'Terminated': false,
    'Resigned': false,
  };

  bool _analyticsIncludeNewcomers = true;
  bool _analyticsIncludeSeparations = true;

  bool _analyticsReportRequested = false;
  String? _analyticsErrorMessage;
  Map<String, dynamic>? _analyticsReport;

  List<Map<String, dynamic>> _analyticsNewcomersEmployees = const [];
  List<Map<String, dynamic>> _analyticsSeparationsEmployees = const [];

  String _analyticsNewcomersSearchQuery = '';
  String _analyticsSeparationsSearchQuery = '';

  EmployeeNewcomerTerminationAnalyticsProvider({required EmployeeListRepository employeeRepository})
      : _employeeRepository = employeeRepository;

  EmployeeAnalyticsStatus get analyticsStatus => _analyticsStatus;

  DateTime? get analyticsStartDate => _analyticsStartDate;

  DateTime? get analyticsEndDate => _analyticsEndDate;

  int? get analyticsCompanyId => _analyticsCompanyId;

  int? get analyticsLocationId => _analyticsLocationId;

  Map<String, bool> get analyticsEmployeeStatusFilters => Map<String, bool>.unmodifiable(_analyticsEmployeeStatusFilters);

  bool get analyticsIncludeNewcomers => _analyticsIncludeNewcomers;

  bool get analyticsIncludeSeparations => _analyticsIncludeSeparations;

  bool get analyticsReportRequested => _analyticsReportRequested;

  String? get analyticsErrorMessage => _analyticsErrorMessage;

  Map<String, dynamic>? get analyticsReport => _analyticsReport;

  List<Map<String, dynamic>> get analyticsNewcomersEmployees => List<Map<String, dynamic>>.unmodifiable(_analyticsNewcomersEmployees);

  List<Map<String, dynamic>> get analyticsSeparationsEmployees => List<Map<String, dynamic>>.unmodifiable(_analyticsSeparationsEmployees);

  String get analyticsNewcomersSearchQuery => _analyticsNewcomersSearchQuery;

  String get analyticsSeparationsSearchQuery => _analyticsSeparationsSearchQuery;

  String? get analyticsStartDateDisplay {
    final d = _analyticsStartDate;
    if (d == null) return null;
    return DateFormat('dd-MM-yyyy').format(d);
  }

  String? get analyticsEndDateDisplay {
    final d = _analyticsEndDate;
    if (d == null) return null;
    return DateFormat('dd-MM-yyyy').format(d);
  }

  String? get analyticsStartDateForApi {
    final d = _analyticsStartDate;
    if (d == null) return null;
    return DateFormat('yyyy-MM-dd').format(d);
  }

  String? get analyticsEndDateForApi {
    final d = _analyticsEndDate;
    if (d == null) return null;
    return DateFormat('yyyy-MM-dd').format(d);
  }

  void initAnalyticsIfNeeded() {
    _analyticsStartDate ??= DateTime.now().toLocal();
    _analyticsEndDate ??= DateTime.now().toLocal();
  }

  void setAnalyticsStartDate(DateTime? date) {
    _analyticsStartDate = date?.toLocal();
    notifyListeners();
  }

  void setAnalyticsEndDate(DateTime? date) {
    _analyticsEndDate = date?.toLocal();
    notifyListeners();
  }

  void setAnalyticsCompanyId(int? companyId) {
    _analyticsCompanyId = companyId;
    _analyticsLocationId = null;
    notifyListeners();
  }

  void setAnalyticsLocationId(int? locationId) {
    _analyticsLocationId = locationId;
    notifyListeners();
  }

  void toggleAnalyticsEmployeeStatusFilter(String filter, bool value) {
    if (!_analyticsEmployeeStatusFilters.containsKey(filter)) return;
    _analyticsEmployeeStatusFilters[filter] = value;
    notifyListeners();
  }

  void setAnalyticsIncludeNewcomers(bool value) {
    _analyticsIncludeNewcomers = value;
    notifyListeners();
  }

  void setAnalyticsIncludeSeparations(bool value) {
    _analyticsIncludeSeparations = value;
    notifyListeners();
  }

  void setAnalyticsNewcomersSearchQuery(String value) {
    _analyticsNewcomersSearchQuery = value;
    notifyListeners();
  }

  void setAnalyticsSeparationsSearchQuery(String value) {
    _analyticsSeparationsSearchQuery = value;
    notifyListeners();
  }

  List<String> _analyticsStatusFilterForApi() {
    return _analyticsEmployeeStatusFilters.entries
        .where((e) => e.value == true)
        .map((e) => e.key.trim().toLowerCase())
        .toList();
  }

  List<Map<String, dynamic>> _extractEmployees(dynamic section) {
    if (section is Map) {
      final employees = section['employees'];
      if (employees is List) {
        return employees
            .whereType<dynamic>()
            .map((e) => e is Map<String, dynamic> ? e : (e as Map).cast<String, dynamic>())
            .toList();
      }
    }
    return <Map<String, dynamic>>[];
  }

  String? _safeString(dynamic v) {
    if (v == null) return null;
    if (v is String) return v;
    return v.toString();
  }

  bool _matchesQuery(Map<String, dynamic> e, String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    final haystack = <String?>[
      _safeString(e['name']),
      _safeString(e['employee_id']),
      _safeString(e['department']),
      _safeString(e['designation']),
      _safeString(e['company']),
      _safeString(e['location']),
      _safeString(e['employment_status']),
    ].whereType<String>().join(' ').toLowerCase();
    return haystack.contains(q);
  }

  List<Map<String, dynamic>> get analyticsNewcomersFilteredEmployees {
    final q = _analyticsNewcomersSearchQuery.trim();
    if (q.isEmpty) return analyticsNewcomersEmployees;
    return _analyticsNewcomersEmployees.where((e) => _matchesQuery(e, q)).toList();
  }

  List<Map<String, dynamic>> get analyticsSeparationsFilteredEmployees {
    final q = _analyticsSeparationsSearchQuery.trim();
    if (q.isEmpty) return analyticsSeparationsEmployees;
    return _analyticsSeparationsEmployees.where((e) => _matchesQuery(e, q)).toList();
  }

  Future<bool> generateEmployeeAnalyticsReport() async {
    _analyticsReportRequested = true;
    _analyticsStatus = EmployeeAnalyticsStatus.loading;
    _analyticsErrorMessage = null;
    _analyticsReport = null;
    _analyticsNewcomersEmployees = const [];
    _analyticsSeparationsEmployees = const [];
    notifyListeners();

    final startDate = analyticsStartDateForApi;
    final endDate = analyticsEndDateForApi;

    if (startDate == null || endDate == null) {
      _analyticsStatus = EmployeeAnalyticsStatus.error;
      _analyticsErrorMessage = 'Start Date and End Date are required';
      notifyListeners();
      return false;
    }

    if (!_analyticsIncludeNewcomers && !_analyticsIncludeSeparations) {
      _analyticsStatus = EmployeeAnalyticsStatus.error;
      _analyticsErrorMessage = 'Select at least one: Include Newcomers or Include Separations';
      notifyListeners();
      return false;
    }

    try {
      final result = await _employeeRepository.fetchEmployeeNewcomerTerminationCount(
        startDate: startDate,
        endDate: endDate,
        companyId: _analyticsCompanyId,
        locationId: _analyticsLocationId,
        statusFilter: _analyticsStatusFilterForApi(),
        includeNewcomers: _analyticsIncludeNewcomers,
        includeSeparations: _analyticsIncludeSeparations,
      );

      _analyticsReport = result;
      _analyticsNewcomersEmployees = _extractEmployees(result['newcomers']);
      _analyticsSeparationsEmployees = _extractEmployees(result['separations']);

      _analyticsStatus = EmployeeAnalyticsStatus.loaded;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _analyticsStatus = EmployeeAnalyticsStatus.error;
      _analyticsErrorMessage = e.message ?? 'Failed to generate report';
      notifyListeners();
      return false;
    } catch (_) {
      _analyticsStatus = EmployeeAnalyticsStatus.error;
      _analyticsErrorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return false;
    }
  }
}
