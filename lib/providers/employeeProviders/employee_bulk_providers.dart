import 'dart:async';

import 'package:file_picker/file_picker.dart';

import '../../models/employee/employee_bulk_models.dart';
import '../../repositories/employeeRepositories/employee_bulk_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The rows of one bulk job that need attention (rejected by the check, or
/// failed on import), a page at a time. Created by the widget that lists them,
/// for one job.
class EmployeeBulkRowsProvider extends SafeChangeNotifier {
  final EmployeeBulkRepository _repository;
  final String jobId;

  /// Which rows: `invalid` (the default), `valid`, `committed`, `failed`, `all`.
  final String state;
  final int pageSize;

  EmployeeBulkRowsProvider({
    required EmployeeBulkRepository repository,
    required this.jobId,
    this.state = 'invalid',
    this.pageSize = 25,
  }) : _repository = repository;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<EmployeeBulkRow> _rows = const [];
  int _page = 0;
  int _totalCount = 0;
  bool _hasMore = false;
  bool _loadingMore = false;
  bool _disposed = false;

  DataUiStatus get status => _status;
  String? get error => _error;
  List<EmployeeBulkRow> get rows => _rows;
  int get totalCount => _totalCount;
  bool get hasMore => _hasMore;
  bool get isLoadingMore => _loadingMore;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final result = await _repository.fetchRows(
        jobId,
        state: state,
        pageSize: pageSize,
      );
      _rows = result.items;
      _page = result.currentPage;
      _totalCount = result.totalCount;
      _hasMore = result.hasNext;
      _status = result.items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Could not load the rows';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = employeeNetworkError;
    }
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.fetchRows(
        jobId,
        state: state,
        page: _page + 1,
        pageSize: pageSize,
      );
      _rows = [..._rows, ...result.items];
      _page = result.currentPage;
      _hasMore = result.hasNext;
    } catch (_) {
      // A failed page leaves what is shown; the button stays for another try.
    }
    _loadingMore = false;
    notifyListeners();
  }
}

/// The bulk upload dialog's state: the upload types the server offers, the file
/// and the strict-mode choice, then the job — polled while the server works,
/// reviewed, committed or discarded. The stage is the job's own
/// ([EmployeeBulkJob.stage]), never kept separately, so the dialog cannot drift
/// from the server. Created with the dialog, for one company.
class EmployeeBulkUploadProvider extends SafeChangeNotifier {
  final EmployeeBulkRepository _repository;
  final int companyId;

  /// The formats the user may upload in (the ones they hold the permission
  /// for); employees only have Excel. Never empty.
  final List<EmployeeBulkFormat> formats;

  /// The record the upload is scoped to, when it has one (a mess fooding
  /// header): sent with the template request and with the upload.
  final Map<String, String> params;

  /// Called once when a job finishes importing (completed or partial), so the
  /// list behind the dialog can reload.
  final void Function(EmployeeBulkJob job)? onCompleted;

  final Duration _fastInterval;
  final Duration _slowInterval;
  final Duration _backoffAfter;

  EmployeeBulkUploadProvider({
    required EmployeeBulkRepository repository,
    required this.companyId,
    this.formats = const [EmployeeBulkFormat.xlsx],
    this.params = const {},
    this.onCompleted,
    Duration fastInterval = const Duration(milliseconds: 1500),
    Duration slowInterval = const Duration(seconds: 5),
    Duration backoffAfter = const Duration(seconds: 30),
  }) : _repository = repository,
       _fastInterval = fastInterval,
       _slowInterval = slowInterval,
       _backoffAfter = backoffAfter,
       _format = formats.isEmpty ? EmployeeBulkFormat.xlsx : formats.first;

  // ── Options ───────────────────────────────────────────────────────────────

  DataUiStatus _optionsStatus = DataUiStatus.initial;
  String? _optionsError;
  List<EmployeeBulkSpec> _specs = const [];

  DataUiStatus get optionsStatus => _optionsStatus;
  String? get optionsError => _optionsError;
  List<EmployeeBulkSpec> get specs => _specs;

  /// The upload type in use (the only one, for employees).
  EmployeeBulkSpec? get spec => _specs.isEmpty ? null : _specs.first;

  // ── Choose ────────────────────────────────────────────────────────────────

  PlatformFile? _file;
  bool _strict = false;
  bool _downloadingTemplate = false;
  EmployeeBulkFormat _format;

  PlatformFile? get file => _file;

  /// The format being uploaded: it picks the template, the files the picker
  /// offers and the route the upload goes to.
  EmployeeBulkFormat get format => _format;

  /// Refuse to import anything until every row is valid.
  bool get strict => _strict;
  bool get isDownloadingTemplate => _downloadingTemplate;

  // ── Job ───────────────────────────────────────────────────────────────────

  EmployeeBulkJob? _job;
  String? _busyAction;
  String? _error;
  bool _completedReported = false;
  bool _disposed = false;

  Timer? _timer;
  DateTime? _pollStartedAt;

  EmployeeBulkJob? get job => _job;

  /// Which action is in flight (`start`, `commit`, `cancel`), so only the
  /// button the user pressed shows a spinner.
  String? get busyAction => _busyAction;
  bool get isBusy => _busyAction != null;
  String? get error => _error;
  EmployeeBulkStage get stage => _job?.stage ?? EmployeeBulkStage.choose;
  bool get isPolling => _timer != null;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopPolling();
    super.dispose();
  }

  Future<void> loadOptions() async {
    _optionsStatus = DataUiStatus.loading;
    _optionsError = null;
    notifyListeners();
    try {
      _specs = await _repository.fetchOptions(companyId: companyId);
      _optionsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = e.message ?? 'Could not load the upload options';
    } catch (_) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = employeeNetworkError;
    }
    notifyListeners();
  }

  void setFile(PlatformFile? file) {
    _file = file;
    notifyListeners();
  }

  /// Switches the format. A file picked for the other one no longer fits, so it
  /// is dropped.
  void setFormat(EmployeeBulkFormat value) {
    if (_format == value || !formats.contains(value)) return;
    _format = value;
    _file = null;
    notifyListeners();
  }

  void setStrict(bool value) {
    if (_strict == value) return;
    _strict = value;
    notifyListeners();
  }

  Future<bool> downloadTemplate() async {
    _downloadingTemplate = true;
    notifyListeners();
    var saved = false;
    try {
      await _repository.downloadTemplate(
        companyId: companyId,
        specKey: spec?.key,
        format: _format,
        params: params,
      );
      saved = true;
      CustomToast.showToast(
        'Template saved to your Downloads folder',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not download the template',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    _downloadingTemplate = false;
    notifyListeners();
    return saved;
  }

  // ── Upload → review → import ──────────────────────────────────────────────

  /// Uploads the chosen file; the server starts checking it and the job is polled
  /// from here on.
  Future<bool> upload() async {
    final picked = _file;
    if (picked == null) {
      CustomToast.showToast(
        'Please choose the filled-in template first',
        type: ToastType.warning,
      );
      return false;
    }
    _error = null;
    _busyAction = 'start';
    _completedReported = false;
    notifyListeners();
    try {
      final created = await _repository.upload(
        companyId: companyId,
        file: picked,
        specKey: spec?.key,
        strictMode: _strict,
        format: _format,
        params: params,
      );
      _applyJob(created);
      if (created.id.isNotEmpty && created.isWorking) _startPolling(created.id);
      _busyAction = null;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _fail(e.message ?? 'Upload failed');
    } catch (_) {
      _fail(employeeNetworkError);
    }
    return false;
  }

  /// Imports the valid rows (all of them, or nothing, in [strict] mode).
  Future<bool> commit() async {
    final current = _job;
    if (current == null) return false;
    _error = null;
    _busyAction = 'commit';
    notifyListeners();
    try {
      final next = await _repository.commit(current.id, skipInvalid: !_strict);
      _applyJob(next);
      if (next.isWorking) _startPolling(current.id);
      _busyAction = null;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _fail(e.message ?? 'Import failed');
    } catch (_) {
      _fail(employeeNetworkError);
    }
    return false;
  }

  /// Discards the job; nothing was imported.
  Future<bool> cancel() async {
    final current = _job;
    if (current == null) return false;
    _busyAction = 'cancel';
    notifyListeners();
    try {
      final next = await _repository.cancel(current.id);
      _stopPolling();
      _applyJob(next);
      _busyAction = null;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _fail(e.message ?? 'Could not cancel');
    } catch (_) {
      _fail(employeeNetworkError);
    }
    return false;
  }

  Future<bool> downloadErrorReport() async {
    final current = _job;
    if (current == null) return false;
    try {
      await _repository.downloadErrorReport(current.id);
      CustomToast.showToast(
        'Error report saved to your Downloads folder',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not download the error report',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    return false;
  }

  /// Back to choosing a file, for another upload.
  void startOver() {
    _stopPolling();
    _job = null;
    _file = null;
    _strict = false;
    _error = null;
    _busyAction = null;
    _completedReported = false;
    notifyListeners();
  }

  void _fail(String message) {
    _error = message;
    _busyAction = null;
    CustomToast.showToast(message, type: ToastType.error);
    notifyListeners();
  }

  // ── Polling ───────────────────────────────────────────────────────────────

  void _applyJob(EmployeeBulkJob next) {
    _job = next;
    if (next.isTerminal || next.isAwaitingConfirmation) _stopPolling();
    final finished =
        next.status == EmployeeBulkStatus.completed ||
        next.status == EmployeeBulkStatus.partial;
    if (finished && !_completedReported) {
      _completedReported = true;
      onCompleted?.call(next);
    }
  }

  void _startPolling(String jobId) {
    _stopPolling();
    _pollStartedAt = DateTime.now();
    _schedule(jobId, _fastInterval);
  }

  void _schedule(String jobId, Duration delay) {
    _timer = Timer(delay, () => _poll(jobId));
  }

  void _stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _poll(String jobId) async {
    _timer = null;
    try {
      final next = await _repository.fetchStatus(jobId);
      if (_disposed || _job?.id != jobId) return;
      _applyJob(next);
      if (next.isWorking) {
        final started = _pollStartedAt ?? DateTime.now();
        final slow = DateTime.now().difference(started) > _backoffAfter;
        _schedule(jobId, slow ? _slowInterval : _fastInterval);
      }
      notifyListeners();
    } on ApiException catch (e) {
      // A transient failure should not lose the job; a persistent one shows
      // because the job stops advancing.
      _fail(e.message ?? 'Lost contact with the server');
    } catch (_) {
      _fail(employeeNetworkError);
    }
  }
}

/// The bulk upload history: the company's past jobs, a page at a time, newest
/// first. A job that is still working is re-read until it settles; a checked
/// job that nobody imported can be imported from here, and a job's error report
/// is downloadable days later. Created with the sheet, for one company.
class EmployeeBulkHistoryProvider extends SafeChangeNotifier {
  final EmployeeBulkRepository _repository;
  final int companyId;
  final void Function(EmployeeBulkJob job)? onCompleted;
  final Duration _pollInterval;
  static const int _pageSize = 10;

  EmployeeBulkHistoryProvider({
    required EmployeeBulkRepository repository,
    required this.companyId,
    this.onCompleted,
    Duration pollInterval = const Duration(seconds: 2),
  }) : _repository = repository,
       _pollInterval = pollInterval;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<EmployeeBulkJob> _jobs = const [];
  int _page = 1;
  int _totalPages = 1;
  String? _committingId;
  Timer? _timer;
  bool _disposed = false;
  int _serial = 0;

  DataUiStatus get status => _status;
  String? get error => _error;
  List<EmployeeBulkJob> get jobs => _jobs;
  int get page => _page;
  int get totalPages => _totalPages;
  bool get canGoPrevious => _page > 1;
  bool get canGoNext => _page < _totalPages;

  /// The job being imported from this sheet, so its own button spins.
  String? get committingId => _committingId;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }

  Future<void> load({int? page}) async {
    final target = page ?? _page;
    final serial = ++_serial;
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final result = await _repository.fetchHistory(
        companyId: companyId,
        page: target,
        pageSize: _pageSize,
      );
      if (serial != _serial) return;
      _jobs = result.items;
      _page = result.currentPage;
      _totalPages = result.totalPages < 1 ? 1 : result.totalPages;
      _status = result.items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _serial) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Could not load the upload history';
    } catch (_) {
      if (serial != _serial) return;
      _status = DataUiStatus.error;
      _error = employeeNetworkError;
    }
    notifyListeners();
    _pollWhileWorking();
  }

  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await load(page: _page - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await load(page: _page + 1);
  }

  /// Re-reads the page while a job on it is still being worked, so its numbers
  /// and status catch up without the user reloading.
  void _pollWhileWorking() {
    _timer?.cancel();
    _timer = null;
    if (_disposed || !_jobs.any((job) => job.isWorking)) return;
    _timer = Timer(_pollInterval, () async {
      _timer = null;
      if (_disposed) return;
      final before = {for (final job in _jobs) job.id: job.status};
      await _refreshQuietly();
      for (final job in _jobs) {
        final wasWorking = EmployeeBulkStatus.working.contains(before[job.id]);
        final finished =
            job.status == EmployeeBulkStatus.completed ||
            job.status == EmployeeBulkStatus.partial;
        if (wasWorking && finished) onCompleted?.call(job);
      }
      _pollWhileWorking();
    });
  }

  Future<void> _refreshQuietly() async {
    try {
      final result = await _repository.fetchHistory(
        companyId: companyId,
        page: _page,
        pageSize: _pageSize,
      );
      if (_disposed) return;
      _jobs = result.items;
      _totalPages = result.totalPages < 1 ? 1 : result.totalPages;
      notifyListeners();
    } catch (_) {
      // The next tick tries again.
    }
  }

  /// Imports the valid rows of a checked job. True when the import started.
  Future<bool> commitJob(EmployeeBulkJob job) async {
    _committingId = job.id;
    notifyListeners();
    var started = false;
    try {
      await _repository.commit(job.id);
      started = true;
      CustomToast.showToast(
        'Importing ${job.validRows} row${job.validRows == 1 ? '' : 's'}',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Import failed',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    _committingId = null;
    notifyListeners();
    if (started) await load();
    return started;
  }

  Future<bool> downloadErrorReport(EmployeeBulkJob job) async {
    try {
      await _repository.downloadErrorReport(job.id);
      CustomToast.showToast(
        'Error report saved to your Downloads folder',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not download the error report',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    return false;
  }
}
