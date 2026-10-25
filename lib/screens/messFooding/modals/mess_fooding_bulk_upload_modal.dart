import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../providers/messFoodingProviders/mess_fooding_collection_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Bulk-upload a header's collection records from a filled-in workbook.
///
/// The template is generated for this header and pre-filled with its existing
/// records; a row whose employee and date already exist has its amount updated
/// rather than duplicated. The upload is all-or-nothing: if any row is refused
/// nothing is saved, and the refused rows are listed here.
class MessFoodingBulkUploadModal extends StatefulWidget {
  final int payPeriodId;
  final String headerTitle;

  /// Called after a successful upload, so the page behind refreshes its
  /// summary.
  final Future<void> Function()? onUploaded;

  const MessFoodingBulkUploadModal({
    super.key,
    required this.payPeriodId,
    required this.headerTitle,
    this.onUploaded,
  });

  @override
  State<MessFoodingBulkUploadModal> createState() =>
      _MessFoodingBulkUploadModalState();
}

class _MessFoodingBulkUploadModalState
    extends State<MessFoodingBulkUploadModal> {
  static const int _uploadSizeLimitMb = 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MessFoodingCollectionProvider>().resetBulkUploadState();
    });
  }

  Future<void> _downloadTemplate() async {
    final provider = context.read<MessFoodingCollectionProvider>();
    final result = await provider.downloadBulkTemplate(
      payPeriodId: widget.payPeriodId,
    );
    if (!mounted) return;
    if (result == null) {
      final err = provider.bulkError;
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
    final provider = context.read<MessFoodingCollectionProvider>();
    final file = await provider.pickBulkFile(
      uploadSizeLimitMb: _uploadSizeLimitMb,
    );
    if (!mounted) return;
    if (file == null) {
      final err = provider.bulkError;
      if (err != null && err.isNotEmpty) {
        CustomToast.showToast(err, type: ToastType.error);
      }
      return;
    }
    CustomToast.showToast('Selected: ${file.name}', type: ToastType.success);
  }

  Future<void> _upload() async {
    final provider = context.read<MessFoodingCollectionProvider>();
    final result = await provider.uploadBulkFile(
      payPeriodId: widget.payPeriodId,
    );
    if (!mounted) return;

    if (result == null) {
      // The reason is shown in the sheet (the refused rows, or the message).
      return;
    }

    CustomToast.showToast(
      result.message ??
          'Upload complete. Created: ${result.created}, '
              'Updated: ${result.updated}',
      type: ToastType.success,
    );
    await widget.onUploaded?.call();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingCollectionProvider>();
    final file = provider.selectedBulkFile;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.upload_file_rounded,
              title: 'Bulk Upload Collection Records',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _infoCard(
                    context,
                    'Uploading for: ${widget.headerTitle}',
                    'Download the template, fill in the employee IDs, dates '
                        'and amounts, then upload it. A row for an employee and '
                        'date that already exist updates its amount. If any row '
                        'has an error, nothing is saved.',
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Step 1: Download Template',
                    style: theme.textTheme.bodySmall?.copyWith(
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
                    style: theme.textTheme.bodySmall?.copyWith(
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
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              IconButton(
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
                    'Supported format: .xlsx (Max ${_uploadSizeLimitMb}MB)',
                    style: theme.textTheme.labelLarge,
                  ),

                  if (provider.bulkRowErrors.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _rowErrorsCard(context, provider),
                  ] else if (provider.bulkError != null &&
                      provider.bulkError!.isNotEmpty &&
                      !provider.isBulkUploading) ...[
                    const SizedBox(height: 16),
                    _messageCard(context, provider.bulkError!),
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

  Widget _rowErrorsCard(
    BuildContext context,
    MessFoodingCollectionProvider provider,
  ) {
    final errors = provider.bulkRowErrors;
    final theme = Theme.of(context);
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
            '${errors.length} row(s) had errors — nothing was saved',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          for (final error in errors)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• ${error.row}: ${error.error}',
                style: theme.textTheme.labelLarge,
              ),
            ),
        ],
      ),
    );
  }

  Widget _messageCard(BuildContext context, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppTheme.dangerColor.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Text(message, style: Theme.of(context).textTheme.labelLarge),
    );
  }
}
