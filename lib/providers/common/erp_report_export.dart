import '../../repositories/common/report_file_repository.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';
import 'erp_feature_provider.dart';

export '../../repositories/common/report_file_repository.dart'
    show ReportFileFormat;

/// Saving a page's PDF or Excel report to the Downloads folder.
mixin ErpReportExport on ErpFeatureProvider {
  ReportFileRepository get reports;

  bool _isExporting = false;
  bool get isExporting => _isExporting;

  /// Says what was saved, or why nothing was. One export runs at a time.
  Future<void> saveReport({
    required String reportsUrl,
    required String slug,
    required ReportFileFormat format,
    required String companyId,
    required String fileName,
    Map<String, String> params = const {},
  }) async {
    if (_isExporting) return;
    _isExporting = true;
    notifyListeners();
    try {
      final result = await reports.save(
        reportsUrl: reportsUrl,
        slug: slug,
        format: format,
        companyId: companyId,
        fileName: fileName,
        params: params,
      );
      CustomToast.showToast(
        'Exported: ${result.fileName}',
        type: ToastType.success,
      );
    } catch (e) {
      // A refusal or a lost connection arrives as an [ApiException]; anything
      // else is the device failing to save the file.
      CustomToast.showToast(
        e is ApiException && e.message != null
            ? e.message!
            : 'Failed to export the report',
        type: ToastType.error,
      );
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }
}
