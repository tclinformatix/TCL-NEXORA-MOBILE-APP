import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import 'mess_fooding_entry_provider_base.dart';
import 'mess_fooding_messages.dart';

/// The Collections tab of a header: what each employee owes the mess for a day,
/// withheld from their salary by payroll. Adds the bulk upload (a filled-in
/// workbook) to what the disbursements tab does.
class MessFoodingCollectionProvider
    extends MessFoodingEntryProviderBase<MessFoodingCollectionModel> {
  final MessFoodingCollectionRepository _repository;

  MessFoodingCollectionProvider({
    required MessFoodingCollectionRepository repository,
  }) : _repository = repository;

  @override
  String get feature => PermissionFeature.messFoodingCollection;

  /// Guarded by `bulk_upload` (underscore) on the backend.
  @override
  List<String> get extraPermissionActions => const [
    PermissionAction.bulkUploadSnakeCase,
  ];

  @override
  String get entryName => 'collection record';

  bool get hasBulkUploadPermission =>
      hasPermission(feature, PermissionAction.bulkUploadSnakeCase);

  @override
  Future<MessFoodingEntryPage<MessFoodingCollectionModel>> requestPage({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    required int pageSize,
  }) async {
    final response = await _repository.fetchCollections(
      companyId: companyId,
      headerId: headerId,
      startDate: startDate,
      endDate: endDate,
      search: search,
      page: page,
      pageSize: pageSize,
    );
    return MessFoodingEntryPage(items: response.results, page: response.page);
  }

  @override
  Future<void> requestCreate(Map<String, dynamic> data) =>
      _repository.createCollection(data);

  @override
  Future<void> requestUpdate(int id, Map<String, dynamic> data) =>
      _repository.updateCollection(id, data);

  @override
  Future<void> requestDelete(int id) => _repository.deleteCollection(id);

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

  // ── Bulk upload ───────────────────────────────────────────────────────────

  /// The workbook is read by openpyxl, which opens `.xlsx` (and `.xlsm`) only.
  static const List<String> bulkFileExtensions = ['xlsx'];

  DataUiStatus _templateStatus = DataUiStatus.initial;
  DataUiStatus _uploadStatus = DataUiStatus.initial;
  String? _bulkError;
  PlatformFile? _bulkFile;
  MessFoodingBulkUploadResult? _lastUploadResult;
  List<MessFoodingBulkRowError> _rowErrors = const [];

  bool get isTemplateDownloading => _templateStatus == DataUiStatus.loading;
  bool get isBulkUploading => _uploadStatus == DataUiStatus.loading;
  String? get bulkError => _bulkError;
  PlatformFile? get selectedBulkFile => _bulkFile;
  MessFoodingBulkUploadResult? get lastUploadResult => _lastUploadResult;

  /// The rows a refused upload listed; empty when the refusal was anything else
  /// (then [bulkError] is the whole message).
  List<MessFoodingBulkRowError> get bulkRowErrors => _rowErrors;

  Future<DownloadResult?> downloadBulkTemplate({
    required int payPeriodId,
  }) async {
    final companyId = this.companyId;
    final headerId = this.headerId;
    if (companyId == null || headerId == null) return null;

    _templateStatus = DataUiStatus.loading;
    _bulkError = null;
    notifyListeners();
    try {
      final result = await _repository.downloadTemplate(
        companyId: companyId,
        payPeriodId: payPeriodId,
        headerId: headerId,
      );
      _templateStatus = DataUiStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _templateStatus = DataUiStatus.error;
      _bulkError = e.message ?? 'Download failed';
    } catch (_) {
      _templateStatus = DataUiStatus.error;
      _bulkError = messFoodingNetworkError;
    }
    notifyListeners();
    return null;
  }

  Future<PlatformFile?> pickBulkFile({int uploadSizeLimitMb = 10}) async {
    _bulkError = null;

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: bulkFileExtensions,
    );
    if (file == null) return null;

    final size = await file.length();
    if (size == null) {
      _bulkError = 'Failed to get file size';
      notifyListeners();
      return null;
    }
    if (size > uploadSizeLimitMb * 1024 * 1024) {
      _bulkError = 'File is too large. Max size is ${uploadSizeLimitMb}MB';
      notifyListeners();
      return null;
    }

    _bulkFile = file;
    _rowErrors = const [];
    _lastUploadResult = null;
    notifyListeners();
    return file;
  }

  void clearBulkFile() {
    _bulkFile = null;
    _rowErrors = const [];
    notifyListeners();
  }

  /// Uploads the picked workbook. All-or-nothing: on a refusal [bulkError]
  /// holds the message and [bulkRowErrors] the rows it names. Returns the
  /// result on success, null otherwise.
  Future<MessFoodingBulkUploadResult?> uploadBulkFile({
    required int payPeriodId,
  }) async {
    final companyId = this.companyId;
    final headerId = this.headerId;
    final file = _bulkFile;
    if (companyId == null || headerId == null) return null;
    if (file == null) {
      _bulkError = 'Choose a file first';
      notifyListeners();
      return null;
    }

    _uploadStatus = DataUiStatus.loading;
    _bulkError = null;
    _rowErrors = const [];
    _lastUploadResult = null;
    notifyListeners();

    try {
      final result = await _repository.bulkUpload(
        companyId: companyId,
        payPeriodId: payPeriodId,
        headerId: headerId,
        file: await _toMultipartFile(file),
      );
      _lastUploadResult = result;
      _uploadStatus = DataUiStatus.loaded;
      notifyListeners();
      await fetchItems(page: 1);
      return result;
    } on ApiException catch (e) {
      _uploadStatus = DataUiStatus.error;
      _bulkError = e.message ?? 'Bulk upload failed';
      _rowErrors = parseMessFoodingBulkRowErrors(e.message);
    } catch (_) {
      _uploadStatus = DataUiStatus.error;
      _bulkError = messFoodingNetworkError;
    }
    notifyListeners();
    return null;
  }

  void resetBulkUploadState() {
    _templateStatus = DataUiStatus.initial;
    _uploadStatus = DataUiStatus.initial;
    _bulkError = null;
    _bulkFile = null;
    _lastUploadResult = null;
    _rowErrors = const [];
    notifyListeners();
  }

  Future<MultipartFile> _toMultipartFile(PlatformFile file) async {
    if (kIsWeb) {
      return MultipartFile.fromBytes(
        await file.readAsBytes(),
        filename: file.name,
      );
    }
    final path = file.path;
    if (path == null || path.isEmpty) throw Exception('Unable to read file');
    return MultipartFile.fromFile(path, filename: file.name);
  }

  @override
  void resetState() {
    _templateStatus = DataUiStatus.initial;
    _uploadStatus = DataUiStatus.initial;
    _bulkError = null;
    _bulkFile = null;
    _lastUploadResult = null;
    _rowErrors = const [];
    super.resetState();
  }
}
