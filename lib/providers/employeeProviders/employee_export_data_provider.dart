import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:file_saver/file_saver.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';

import '../../repositories/employeeRepositories/employee_list_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';

enum EmployeeExportDataStatus { initial, loading, loaded, error }

class EmployeeExportDataProvider extends ChangeNotifier {
  final EmployeeListRepository _employeeRepository;
  final DownloadManager _downloadManager;

  EmployeeExportDataProvider({
    required EmployeeListRepository employeeRepository,
    required DownloadManager downloadManager,
  })  : _employeeRepository = employeeRepository,
        _downloadManager = downloadManager;

  EmployeeExportDataStatus _exportDataStatus = EmployeeExportDataStatus.initial;
  EmployeeExportDataStatus _exportFormatsStatus = EmployeeExportDataStatus.initial;
  EmployeeExportDataStatus _exportPreviewStatus = EmployeeExportDataStatus.initial;
  EmployeeExportDataStatus _exportFileStatus = EmployeeExportDataStatus.initial;

  int? _exportDataCompanyId;
  int? _exportDataLocationId;
  int? _exportDataDepartmentId;

  String? _exportDataEmployeeStatus;

  DateTime? _hireDateFrom;
  DateTime? _hireDateTo;

  String? _exportDataSearchQuery = '';

  String _selectedPdfLayout = 'portrait';

  bool? _exportDataIncludeDetailedInformation;

  bool _exportDataPreviewRequested = false;
  bool _exportDataReportRequested = false;

  String? _exportDataErrorMessage;

  Map<String, dynamic>? _exportFormats;
  Map<String, dynamic>? _exportPreview;

  int _exportPreviewLimitRate = 10;

  DownloadResult? _lastDownloadedFile;

  EmployeeExportDataStatus get exportDataStatus => _exportDataStatus;

  EmployeeExportDataStatus get exportFormatsStatus => _exportFormatsStatus;

  EmployeeExportDataStatus get exportPreviewStatus => _exportPreviewStatus;

  EmployeeExportDataStatus get exportFileStatus => _exportFileStatus;

  int? get exportDataCompanyId => _exportDataCompanyId;
  int? get exportDataLocationId => _exportDataLocationId;
  int? get exportDataDepartmentId => _exportDataDepartmentId;

  String? get exportDataEmployeeStatus => _exportDataEmployeeStatus;

  String? get exportDataSearchQuery => _exportDataSearchQuery;
  String? get selectedPdfLayout => _selectedPdfLayout;

  bool? get exportDataIncludeDetailedInformation => _exportDataIncludeDetailedInformation;

  bool get exportDataPreviewRequested => _exportDataPreviewRequested;

  bool get exportDataReportRequested => _exportDataReportRequested;

  String? get exportDataErrorMessage => _exportDataErrorMessage;

  Map<String, dynamic>? get exportFormats => _exportFormats;

  Map<String, dynamic>? get exportPreview => _exportPreview;

  int get exportPreviewLimitRate => _exportPreviewLimitRate;

  DownloadResult? get lastDownloadedFile => _lastDownloadedFile;

  String _defaultExportFilename(String extension) {
    final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return 'Employees_$ts.$extension';
  }

  MimeType _mimeTypeForExtension(String extension) {
    final ext = extension.toLowerCase();
    switch (ext) {
      case 'csv':
        return MimeType.csv;
      case 'xlsx':
        return MimeType.microsoftExcel;
      case 'pdf':
        return MimeType.pdf;
      default:
        return MimeType.other;
    }
  }

  bool get isCompanySelected => _exportDataCompanyId != null;

  bool get isLoadingAny => _exportFormatsStatus == EmployeeExportDataStatus.loading || _exportPreviewStatus == EmployeeExportDataStatus.loading || _exportFileStatus == EmployeeExportDataStatus.loading;

  bool get isCsvAvailable => (_exportFormats is Map) && ((_exportFormats!['csv'] is Map) ? ((_exportFormats!['csv']['available'] == true)) : false);

  bool get isExcelAvailable => (_exportFormats is Map) && ((_exportFormats!['excel'] is Map) ? ((_exportFormats!['excel']['available'] == true)) : false);

  bool get isPdfAvailable => (_exportFormats is Map) && ((_exportFormats!['pdf'] is Map) ? ((_exportFormats!['pdf']['available'] == true)) : false);

  String? get exportDataHireDateFromDisplay {
    final d = _hireDateFrom;
    if (d == null) return null;
    return DateFormat('dd-MM-yyyy').format(d);
  }

  String? get exportDataHireDateToDisplay {
    final d = _hireDateTo;
    if (d == null) return null;
    return DateFormat('dd-MM-yyyy').format(d);
  }

  String? get exportDataHireDateFromForApi {
    final d = _hireDateFrom;
    if (d == null) return null;
    return DateFormat('yyyy-MM-dd').format(d);
  }

  String? get exportDataHireDateToForApi {
    final d = _hireDateTo;
    if (d == null) return null;
    return DateFormat('yyyy-MM-dd').format(d);
  }

  void _resetExportDataState() {
    _exportPreview = null;
    _exportDataPreviewRequested = false;
    _exportDataReportRequested = false;
    _exportDataErrorMessage = null;
  }

  void setExportDataCompanyId(int? companyId) {
    _exportDataCompanyId = companyId;
    _exportDataLocationId = null;
    _exportDataDepartmentId = null;
    _exportDataEmployeeStatus = null;
    _resetExportDataState();
    notifyListeners();
  }

  void setExportDataLocationId(int? locationId) {
    _exportDataLocationId = locationId;
    _resetExportDataState();
    notifyListeners();
  }

  void setExportDataDepartmentId(int? departmentId) {
    _exportDataDepartmentId = departmentId;
    _resetExportDataState();
    notifyListeners();
  }

  void setExportDataEmployeeStatus(String? status) {
    _exportDataEmployeeStatus = status;
    _resetExportDataState();
    notifyListeners();
  }

  void setExportDataHireDateFrom(DateTime? date) {
    _hireDateFrom = date;
    _resetExportDataState();
    notifyListeners();
  }

  void setExportDataHireDateTo(DateTime? date) {
    _hireDateTo = date;
    _exportPreview = null;
    _exportDataPreviewRequested = false;
    _exportDataErrorMessage = null;
    notifyListeners();
  }

  void setExportDataIncludeDetailedInformation(bool? value) {
    _exportDataIncludeDetailedInformation = value;
    _exportPreview = null;
    _exportDataPreviewRequested = false;
    _exportDataErrorMessage = null;
    notifyListeners();
  }

  void setExportPdfLayout(String value) {
    final v = value.trim().toLowerCase();
    _selectedPdfLayout = v;
    notifyListeners();
  }

  void setExportPreviewLimitRate(int value) {
    _exportPreviewLimitRate = value;
    notifyListeners();
  }

  void setExportDataSearchQuery(String? value) {
    _exportDataSearchQuery = value;
    notifyListeners();
  }

  Future<void> loadExportFormats({bool force = false}) async {
    if (!force && (_exportFormatsStatus == EmployeeExportDataStatus.loading || _exportFormatsStatus == EmployeeExportDataStatus.loaded)) {
      return;
    }

    _exportFormatsStatus = EmployeeExportDataStatus.loading;
    _exportDataErrorMessage = null;
    notifyListeners();

    try {
      final res = await _employeeRepository.fetchEmployeeExportFormats();
      _exportFormats = res;
      _exportFormatsStatus = EmployeeExportDataStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _exportFormatsStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = e.message ?? 'Failed to load export formats';
      notifyListeners();
    } catch (_) {
      _exportFormatsStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<bool> loadExportPreview() async {
    _exportDataPreviewRequested = true;
    _exportPreviewStatus = EmployeeExportDataStatus.loading;
    _exportDataErrorMessage = null;
    _exportPreview = null;
    notifyListeners();

    final companyId = _exportDataCompanyId;
    if (companyId == null) {
      _exportPreviewStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = 'Company is required';
      notifyListeners();
      return false;
    }

    try {
      final res = await _employeeRepository.fetchEmployeeExportPreview(
        companyId: companyId,
        locationId: _exportDataLocationId,
        departmentId: _exportDataDepartmentId,
        status: _exportDataEmployeeStatus,
        hireDateFrom: exportDataHireDateFromForApi,
        hireDateTo: exportDataHireDateToForApi,
        searchTerm: _exportDataSearchQuery,
        detailed: _exportDataIncludeDetailedInformation,
        limitRate: _exportPreviewLimitRate,
      );
      _exportPreview = res;
      _exportPreviewStatus = EmployeeExportDataStatus.loaded;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _exportPreviewStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = e.message ?? 'Failed to load preview';
      notifyListeners();
      return false;
    } catch (_) {
      _exportPreviewStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return false;
    }
  }

  Future<DownloadResult?> exportCsv() async {
    final companyId = _exportDataCompanyId;
    if (companyId == null) {
      _exportDataErrorMessage = 'Company is required';
      notifyListeners();
      return null;
    }

    _exportDataReportRequested = true;
    _exportFileStatus = EmployeeExportDataStatus.loading;
    _exportDataErrorMessage = null;
    notifyListeners();

    try {
      final url = _employeeRepository.buildEmployeeExportUrl(
        format: EmployeeExportFormat.csv,
        companyId: companyId,
        locationId: _exportDataLocationId,
        departmentId: _exportDataDepartmentId,
        status: _exportDataEmployeeStatus,
        hireDateFrom: exportDataHireDateFromForApi,
        hireDateTo: exportDataHireDateToForApi,
        searchTerm: _exportDataSearchQuery,
        detailed: _exportDataIncludeDetailedInformation,
      );

      final filename = _defaultExportFilename('csv');
      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: _mimeTypeForExtension('csv'),
      );

      _lastDownloadedFile = result;
      _exportFileStatus = EmployeeExportDataStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      log("exportCsv error: ${e.toString()}");
      _exportFileStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = e.message ?? 'Export failed';
      notifyListeners();
      return null;
    } catch (_) {
      _exportFileStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }

  Future<DownloadResult?> exportExcel() async {
    final companyId = _exportDataCompanyId;
    if (companyId == null) {
      _exportDataErrorMessage = 'Company is required';
      notifyListeners();
      return null;
    }

    _exportDataReportRequested = true;
    _exportFileStatus = EmployeeExportDataStatus.loading;
    _exportDataErrorMessage = null;
    notifyListeners();

    try {
      final url = _employeeRepository.buildEmployeeExportUrl(
        format: EmployeeExportFormat.excel,
        companyId: companyId,
        locationId: _exportDataLocationId,
        departmentId: _exportDataDepartmentId,
        status: _exportDataEmployeeStatus,
        hireDateFrom: exportDataHireDateFromForApi,
        hireDateTo: exportDataHireDateToForApi,
        searchTerm: _exportDataSearchQuery,
        detailed: _exportDataIncludeDetailedInformation,
      );

      final filename = _defaultExportFilename('xlsx');
      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: _mimeTypeForExtension('xlsx'),
      );

      _lastDownloadedFile = result;
      _exportFileStatus = EmployeeExportDataStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      log("exportExcel error: ${e.toString()}");
      _exportFileStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = e.message ?? 'Export failed';
      notifyListeners();
      return null;
    } catch (_) {
      _exportFileStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }

  Future<DownloadResult?> exportPdf() async {
    final companyId = _exportDataCompanyId;
    if (companyId == null) {
      _exportDataErrorMessage = 'Company is required';
      notifyListeners();
      return null;
    }

    _exportDataReportRequested = true;
    _exportFileStatus = EmployeeExportDataStatus.loading;
    _exportDataErrorMessage = null;
    notifyListeners();

    try {
      final url = _employeeRepository.buildEmployeeExportUrl(
        format: EmployeeExportFormat.pdf,
        companyId: companyId,
        layout: _selectedPdfLayout,
        locationId: _exportDataLocationId,
        departmentId: _exportDataDepartmentId,
        status: _exportDataEmployeeStatus,
        hireDateFrom: exportDataHireDateFromForApi,
        hireDateTo: exportDataHireDateToForApi,
        searchTerm: _exportDataSearchQuery,
        detailed: _exportDataIncludeDetailedInformation,
      );

      final filename = _defaultExportFilename('pdf');
      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: _mimeTypeForExtension('pdf'),
      );

      _lastDownloadedFile = result;
      _exportFileStatus = EmployeeExportDataStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      log("exportPdf error: ${e.toString()}");
      _exportFileStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = e.message ?? 'Export failed';
      notifyListeners();
      return null;
    } catch (_) {
      _exportFileStatus = EmployeeExportDataStatus.error;
      _exportDataErrorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }

  void resetExportDataState() {
    _exportDataCompanyId = null;
    _exportDataLocationId = null;
    _exportDataDepartmentId = null;
    _exportDataEmployeeStatus = null;
    _exportDataSearchQuery = '';
    _hireDateFrom = null;
    _hireDateTo = null;
    _exportDataIncludeDetailedInformation = false;
    _exportDataPreviewRequested = false;
    _exportDataReportRequested = false;
    _exportDataErrorMessage = null;
    _exportFormats = null;
    _exportPreview = null;
    _lastDownloadedFile = null;
    _exportDataStatus = EmployeeExportDataStatus.initial;
    _exportFormatsStatus = EmployeeExportDataStatus.initial;
    _exportPreviewStatus = EmployeeExportDataStatus.initial;
    _exportFileStatus = EmployeeExportDataStatus.initial;
    _selectedPdfLayout = 'portrait';
    notifyListeners();
  }
}