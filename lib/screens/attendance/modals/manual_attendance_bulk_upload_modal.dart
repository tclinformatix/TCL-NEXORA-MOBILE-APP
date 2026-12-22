import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../providers/attendanceProviders/manual_attendance_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Bulk-upload manual attendance from a filled-in template spreadsheet.
///
/// The company scope comes from whatever the list screen is currently
/// filtered to (`provider.selectedCompany`), so this modal is only opened
/// when a company is selected.
class ManualAttendanceBulkUploadModal extends StatefulWidget {
  const ManualAttendanceBulkUploadModal({super.key});

  @override
  State<ManualAttendanceBulkUploadModal> createState() =>
      _ManualAttendanceBulkUploadModalState();
}

class _ManualAttendanceBulkUploadModalState
    extends State<ManualAttendanceBulkUploadModal> {
  static const int _uploadSizeLimitMb = 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ManualAttendanceProvider>().resetBulkUploadState();
    });
  }

  Future<void> _downloadTemplate() async {
    final provider = context.read<ManualAttendanceProvider>();
    final result = await provider.downloadBulkTemplate();
    if (!mounted) return;
    if (result == null) {
      final err = provider.bulkUploadError;
      if (err != null && err.isNotEmpty) {
        CustomToast.showToast(err, type: ToastType.error);
      }
      return;
    }
    CustomToast.showToast(
      'Downloaded: ${result.fileName}',
      type: ToastType.success,
    );
  }

  Future<void> _pickFile() async {
    final provider = context.read<ManualAttendanceProvider>();
    final file = await provider.pickBulkFile(
      uploadSizeLimitMb: _uploadSizeLimitMb,
    );
    if (!mounted || file == null) {
      final err = provider.bulkUploadError;
      if (err != null && err.isNotEmpty) {
        CustomToast.showToast(err, type: ToastType.error);
      }
      return;
    }
    CustomToast.showToast('Selected: ${file.name}', type: ToastType.success);
  }

  Future<void> _upload() async {
    final provider = context.read<ManualAttendanceProvider>();
    final result = await provider.uploadBulkFile();
    if (!mounted) return;

    if (result == null) {
      final err = provider.bulkUploadError;
      if (err != null && err.isNotEmpty) {
        CustomToast.showToast(err, type: ToastType.error);
      }
      return;
    }

    if (result.hasError) {
      CustomToast.showToast(
        result.error ??
            result.errors.firstOrNull ??
            'Upload completed with errors',
        type: ToastType.warning,
      );
      return;
    }

    final created = result.totalCreated ?? 0;
    final updated = result.totalUpdated ?? 0;
    CustomToast.showToast(
      result.message ?? 'Upload complete. Created: $created, Updated: $updated',
      type: ToastType.success,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ManualAttendanceProvider>();
    final companyName = provider.selectedCompany?.name ?? '';
    final file = provider.selectedBulkFile;
    final result = provider.lastBulkUploadResult;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.upload_file_rounded,
              title: 'Bulk Upload Manual Attendance',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _infoCard(
                    context,
                    'Uploading for: ${companyName.isEmpty ? 'selected company' : companyName}',
                    'Download the template, fill it in and upload it here. '
                        'Rows with errors are reported back and skipped.',
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Step 1: Download Template',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: provider.isTemplateDownloading
                        ? null
                        : _downloadTemplate,
                    icon: provider.isTemplateDownloading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_download_outlined),
                    label: const Text('Download Template'),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Step 2: Upload Completed File',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(40),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: file == null
                        ? Column(
                            children: [
                              Icon(
                                Icons.file_present_outlined,
                                size: 56,
                                color: Colors.grey.withAlpha(120),
                              ),
                              const SizedBox(height: 8),
                              const Text('No file chosen'),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: provider.isBulkUploading
                                    ? null
                                    : _pickFile,
                                child: const Text('Choose File'),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Icon(
                                Icons.insert_drive_file_rounded,
                                size: 36,
                                color: Colors.green.shade700.withAlpha(150),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  file.name,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Clear',
                                onPressed: provider.isBulkUploading
                                    ? null
                                    : provider.clearBulkFile,
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Supported formats: .xlsx, .xls, .csv (Max ${_uploadSizeLimitMb}MB)',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),

                  if (result != null && result.errors.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _errorsCard(context, result.errors),
                  ],

                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: (file == null || provider.isBulkUploading)
                        ? null
                        : _upload,
                    icon: provider.isBulkUploading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_upload_outlined),
                    label: const Text('Upload'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(BuildContext context, String title, String body) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.teal.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(body, style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }

  Widget _errorsCard(BuildContext context, List<String> errors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppTheme.dangerColor.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${errors.length} row(s) had errors',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          ...errors.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• $e',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
