import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:file_saver/file_saver.dart';

import '../../repositories/employeeRepositories/employee_list_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';

enum EmployeeBulkOperationType {
  addEmployees,
  addPersonalInfo,
  addContactInfo,
  addBankInfo,
}

enum EmployeeBulkOperationStatus {
  initial,
  loading,
  loaded,
  error,
}

class EmployeeBulkOperationsProvider extends ChangeNotifier {
  final EmployeeListRepository _employeeRepository;
  final DownloadManager _downloadManager;

  EmployeeBulkOperationsProvider({
    required EmployeeListRepository employeeRepository,
    required DownloadManager downloadManager,
  })  : _employeeRepository = employeeRepository,
        _downloadManager = downloadManager;

  int? _companyId;

  EmployeeBulkOperationStatus _downloadStatus = EmployeeBulkOperationStatus.initial;
  EmployeeBulkOperationStatus _uploadStatus = EmployeeBulkOperationStatus.initial;

  String? _errorMessage;
  Map<String, dynamic>? _lastUploadResponse;

  PlatformFile? _selectedFile;

  int? get companyId => _companyId;

  bool get isCompanySelected => _companyId != null;

  EmployeeBulkOperationStatus get downloadStatus => _downloadStatus;
  EmployeeBulkOperationStatus get uploadStatus => _uploadStatus;

  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get lastUploadResponse => _lastUploadResponse;

  PlatformFile? get selectedFile => _selectedFile;

  bool get isDownloading => _downloadStatus == EmployeeBulkOperationStatus.loading;
  bool get isUploading => _uploadStatus == EmployeeBulkOperationStatus.loading;

  void setCompanyId(int? companyId) {
    _companyId = companyId;
    _selectedFile = null;
    _errorMessage = null;
    _lastUploadResponse = null;
    _downloadStatus = EmployeeBulkOperationStatus.initial;
    _uploadStatus = EmployeeBulkOperationStatus.initial;
    notifyListeners();
  }

  void clearSelectedFile() {
    _selectedFile = null;
    notifyListeners();
  }

  void reset() {
    setCompanyId(null);
  }

  Future<PlatformFile?> pickFile({int uploadSizeLimitMb = 10}) async {
    if (_companyId == null) return null;

    _errorMessage = null;

    final res = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      withData: kIsWeb,
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'xls', 'csv'],
    );

    if (res == null || res.files.isEmpty) return null;

    final file = res.files.first;
    final maxBytes = uploadSizeLimitMb * 1024 * 1024;
    if ((file.size) > maxBytes) {
      _errorMessage = 'File is too large. Max size is ${uploadSizeLimitMb}MB';
      notifyListeners();
      return null;
    }

    _selectedFile = file;
    notifyListeners();
    return file;
  }

  MimeType _mimeTypeForTemplate(EmployeeBulkOperationType type) {
    switch (type) {
      case EmployeeBulkOperationType.addEmployees:
      case EmployeeBulkOperationType.addPersonalInfo:
      case EmployeeBulkOperationType.addContactInfo:
      case EmployeeBulkOperationType.addBankInfo:
        return MimeType.microsoftExcel;
    }
  }

  String _templateFilename(EmployeeBulkOperationType type) {
    final ts = DateTime.now().toLocal().millisecondsSinceEpoch;
    switch (type) {
      case EmployeeBulkOperationType.addEmployees:
        return 'bulk_add_employees_template_$ts.xlsx';
      case EmployeeBulkOperationType.addPersonalInfo:
        return 'personal_information_template_$ts.xlsx';
      case EmployeeBulkOperationType.addContactInfo:
        return 'contact_information_template_$ts.xlsx';
      case EmployeeBulkOperationType.addBankInfo:
        return 'bank_information_template_$ts.xlsx';
    }
  }

  String _templateUrl(EmployeeBulkOperationType type, {required int companyId}) {
    switch (type) {
      case EmployeeBulkOperationType.addEmployees:
        return _employeeRepository.buildBulkAddEmployeesTemplateDownloadUrl(companyId: companyId);
      case EmployeeBulkOperationType.addPersonalInfo:
        return _employeeRepository.buildBulkPersonalInfoTemplateDownloadUrl();
      case EmployeeBulkOperationType.addContactInfo:
        return _employeeRepository.buildBulkContactInfoTemplateDownloadUrl();
      case EmployeeBulkOperationType.addBankInfo:
        return _employeeRepository.buildBulkBankInfoTemplateDownloadUrl();
    }
  }

  Future<DownloadResult?> downloadTemplate(EmployeeBulkOperationType type) async {
    final companyId = _companyId;
    if (companyId == null) {
      _errorMessage = 'Company is required';
      notifyListeners();
      return null;
    }

    _downloadStatus = EmployeeBulkOperationStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final url = _templateUrl(type, companyId: companyId);
      final filename = _templateFilename(type);
      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: _mimeTypeForTemplate(type),
      );

      _downloadStatus = EmployeeBulkOperationStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _downloadStatus = EmployeeBulkOperationStatus.error;
      _errorMessage = e.message ?? 'Download failed';
      notifyListeners();
      return null;
    } catch (_) {
      _downloadStatus = EmployeeBulkOperationStatus.error;
      _errorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }

  Future<Map<String, dynamic>?> uploadSelectedFile(EmployeeBulkOperationType type) async {
    final companyId = _companyId;
    final file = _selectedFile;

    if (companyId == null) {
      _errorMessage = 'Company is required';
      notifyListeners();
      return null;
    }

    if (file == null) {
      _errorMessage = 'Please choose a file first';
      notifyListeners();
      return null;
    }

    _uploadStatus = EmployeeBulkOperationStatus.loading;
    _errorMessage = null;
    _lastUploadResponse = null;
    notifyListeners();

    try {
      final multipart = await _toMultipartFile(file);
      final Map<String, dynamic> res;
      switch (type) {
        case EmployeeBulkOperationType.addEmployees:
          res = await _employeeRepository.uploadBulkAddEmployees(companyId: companyId, file: multipart);
          break;
        case EmployeeBulkOperationType.addPersonalInfo:
          res = await _employeeRepository.uploadBulkPersonalInfo(companyId: companyId, file: multipart);
          break;
        case EmployeeBulkOperationType.addContactInfo:
          res = await _employeeRepository.uploadBulkContactInfo(companyId: companyId, file: multipart);
          break;
        case EmployeeBulkOperationType.addBankInfo:
          res = await _employeeRepository.uploadBulkBankInfo(companyId: companyId, file: multipart);
          break;
      }

      _lastUploadResponse = res;
      _uploadStatus = EmployeeBulkOperationStatus.loaded;
      notifyListeners();
      return res;
    } on ApiException catch (e) {
      _uploadStatus = EmployeeBulkOperationStatus.error;
      _errorMessage = e.message ?? 'Upload failed';
      notifyListeners();
      return null;
    } catch (_) {
      _uploadStatus = EmployeeBulkOperationStatus.error;
      _errorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }

  Future<MultipartFile> _toMultipartFile(PlatformFile file) async {
    final filename = file.name;

    if (kIsWeb) {
      final bytes = file.bytes;
      if (bytes == null) {
        throw Exception('Unable to read file');
      }
      return MultipartFile.fromBytes(bytes, filename: filename);
    }

    final path = file.path;
    if (path == null || path.isEmpty) {
      throw Exception('Unable to read file');
    }

    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux || Platform.isAndroid || Platform.isIOS) {
      return MultipartFile.fromFile(path, filename: filename);
    }

    return MultipartFile.fromFile(path, filename: filename);
  }
}
