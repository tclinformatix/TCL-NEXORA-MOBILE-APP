import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../services/download_manager.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'employee_leave_document_tile.dart';

// Building blocks shared by the leave-request form modals
// (`EmployeeLeaveFormModal`, `MyLeaveRequestFormModal`): the balance strip,
// policy terms, requested-duration banner, date pair and document attach/remove
// section. Each modal keeps its own state and cascade logic and only hands
// these widgets the data to show.

const leaveDocumentExtensions = ['pdf', 'png', 'jpg', 'jpeg', 'doc', 'docx'];
const leaveDocumentMaxBytes = 5 * 1024 * 1024;

String formatLeaveFileSize(int? bytes) {
  if (bytes == null) return 'Error reading size';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Lets the user pick supporting documents and returns the ones within the
/// size limit; oversized files are skipped with a warning toast.
Future<List<PlatformFile>> pickLeaveDocuments() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: leaveDocumentExtensions,
  );
  if (files.isEmpty) return const [];

  final oversized = <String>[];
  final accepted = <PlatformFile>[];
  for (final file in files) {
    final pickedFileSize = await file.length();
    if (pickedFileSize == null) {
      CustomToast.showToast('Failed to get file size', type: ToastType.error);
      return const [];
    }
    if (pickedFileSize > leaveDocumentMaxBytes) {
      oversized.add(file.name);
    } else {
      accepted.add(file);
    }
  }
  if (oversized.isNotEmpty) {
    CustomToast.showToast(
      '${oversized.join(', ')} exceed${oversized.length == 1 ? 's' : ''} the 5MB limit and was not added',
      type: ToastType.warning,
    );
  }
  return accepted;
}

ShapeDecoration _panelDecoration(BuildContext context, {double radius = 12}) {
  return ShapeDecoration(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Read-only summary shown in edit mode, where the leave policy (and, for HR
/// edits, the employee) can no longer be changed.
class LeaveFixedSummaryCard extends StatelessWidget {
  /// "Name (ID)" of the employee; omitted for self-service requests.
  final String? employeeText;
  final String leaveType;

  const LeaveFixedSummaryCard({
    super.key,
    this.employeeText,
    required this.leaveType,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _panelDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (employeeText != null) ...[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    'EMPLOYEE',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  Text(
                    employeeText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
          Column(
            crossAxisAlignment: employeeText == null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            spacing: 4,
            children: [
              Text(
                'LEAVE TYPE',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              OutlinedChip(label: leaveType, color: AppTheme.primaryColor),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Balance Year …" strip with the entitlement / taken / pending figures.
class LeaveBalanceBreakdownCard extends StatelessWidget {
  final EmployeeLeavePolicyBreakdownModel breakdown;

  const LeaveBalanceBreakdownCard({super.key, required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final b = breakdown;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _panelDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          GenericChip(
            label: 'Balance Year ${b.year}',
            color: AppTheme.secondaryColor,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _stat(context, 'Entitlement', b.annualLeaveEntitlement),
              _stat(context, 'Carried Over', b.carryForwardBalance),
              _stat(context, 'Taken', b.totalUsedDays),
              _stat(context, 'Balance', b.currentLeaveBalance),
              _stat(context, 'Pending', b.pendingLeaveDays),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: Colors.green.withAlpha(40),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Column(
              children: [
                Text(
                  'USABLE NOW',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Colors.green.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${b.usableLeaveDays} Days',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.green.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, String label, int value) {
    return Container(
      width: 96,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: ShapeDecoration(
        color: Theme.of(context).cardColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Column(
        children: [
          Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '$value Days',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

/// Collapsible "View Policy Terms" block. Give it a `ValueKey` of the policy id
/// so it collapses again when the selected policy changes.
class LeavePolicyTermsToggle extends StatefulWidget {
  final String terms;

  const LeavePolicyTermsToggle({super.key, required this.terms});

  @override
  State<LeavePolicyTermsToggle> createState() => _LeavePolicyTermsToggleState();
}

class _LeavePolicyTermsToggleState extends State<LeavePolicyTermsToggle> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'View Policy Terms',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                _expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: AppTheme.primaryColor,
                size: 18,
              ),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _expanded
                ? Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: _panelDecoration(context),
                    child: Text(
                      widget.terms,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

/// Start / End date pair (side by side on wide layouts, stacked otherwise).
class LeaveDateRangeFields extends StatelessWidget {
  final TextEditingController startController;
  final TextEditingController endController;
  final bool startEnabled;
  final bool endEnabled;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;

  const LeaveDateRangeFields({
    super.key,
    required this.startController,
    required this.endController,
    required this.startEnabled,
    required this.endEnabled,
    required this.onPickStart,
    required this.onPickEnd,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final startField = CustomTextFormField(
          isRequired: true,
          controller: startController,
          label: 'Start Date',
          hint: 'Select date',
          enabled: startEnabled,
          isReadOnly: true,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          onTap: onPickStart,
        );
        final endField = CustomTextFormField(
          isRequired: true,
          controller: endController,
          label: 'End Date',
          hint: 'Select date',
          enabled: endEnabled,
          isReadOnly: true,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          onTap: onPickEnd,
        );
        if (constraints.maxWidth > 500) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: startField),
              const SizedBox(width: 16),
              Expanded(child: endField),
            ],
          );
        }
        return Column(
          children: [startField, const SizedBox(height: 16), endField],
        );
      },
    );
  }
}

/// "Requested duration (working days)" banner plus the blocking-reason
/// warning when the preview says the request cannot be submitted.
class LeaveDurationBanner extends StatelessWidget {
  final EmployeeLeaveRequestPreviewModel? preview;
  final bool isLoading;

  const LeaveDurationBanner({
    super.key,
    required this.preview,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final preview = this.preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: ShapeDecoration(
            color: AppTheme.primaryColor.withAlpha(30),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.event_note_rounded, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Requested duration (working days)',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Text(
                  preview == null
                      ? '—'
                      : '${preview.leaveDays} Day${preview.leaveDays == 1 ? '' : 's'}',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
            ],
          ),
        ),
        if (preview != null && !preview.canSubmit)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: ShapeDecoration(
              color: AppTheme.dangerColor.withAlpha(30),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppTheme.dangerColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    preview.blockingReason ??
                        'This leave request cannot be submitted',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppTheme.dangerColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Attach / remove supporting documents. The parent owns the lists (so it can
/// put them in its submit payload); this widget renders them, opens files and
/// reports changes through the callbacks.
class LeaveDocumentsSection extends StatefulWidget {
  final bool isEdit;
  final List<EmployeeLeaveDocumentModel> existingDocuments;
  final int removedCount;
  final List<PlatformFile> newDocuments;
  final ValueChanged<List<PlatformFile>> onAddDocuments;
  final ValueChanged<EmployeeLeaveDocumentModel> onRemoveExisting;
  final ValueChanged<PlatformFile> onRemoveNew;

  const LeaveDocumentsSection({
    super.key,
    required this.isEdit,
    this.existingDocuments = const [],
    this.removedCount = 0,
    required this.newDocuments,
    required this.onAddDocuments,
    required this.onRemoveExisting,
    required this.onRemoveNew,
  });

  @override
  State<LeaveDocumentsSection> createState() => _LeaveDocumentsSectionState();
}

class _LeaveDocumentsSectionState extends State<LeaveDocumentsSection> {
  final Set<String> _openingKeys = {};

  Future<void> _pick() async {
    final accepted = await pickLeaveDocuments();
    if (accepted.isEmpty || !mounted) return;
    widget.onAddDocuments(accepted);
  }

  Future<void> _viewExisting(EmployeeLeaveDocumentModel document) async {
    final key = 'existing-${document.id}';
    setState(() => _openingKeys.add(key));
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: document.documentUrl,
        fileName: document.fileName,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        CustomToast.showToast('Requested Document not found in server', type: ToastType.error);
      }
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingKeys.remove(key));
    }
  }

  Future<void> _viewNew(PlatformFile file) async {
    final key = 'new-${identityHashCode(file)}';
    setState(() => _openingKeys.add(key));
    try {
      await context.read<DownloadManager>().openLocalFile(
        fileName: file.name,
        filePath: file.path,
        bytes: await file.readAsBytes(),
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingKeys.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.isEdit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isEdit
                    ? 'Existing Attached Documents'
                    : 'Attach Supporting Documents',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            Text(
              'PDF, PNG, JPG, DOC (Max 5MB)',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (isEdit) ...[
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final doc in widget.existingDocuments)
                  EmployeeLeaveDocumentTile(
                    fileName: doc.fileName,
                    extension: employeeLeaveFileExtension(doc.fileName),
                    networkImageUrl: doc.documentUrl,
                    trailingBadge: GenericChip(
                      label: 'Existing',
                      color: Colors.blue,
                      fontSize: Theme.of(
                        context,
                      ).textTheme.labelMedium?.fontSize,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                    ),
                    onView: () => _viewExisting(doc),
                    onRemove: () => widget.onRemoveExisting(doc),
                    isOpening: _openingKeys.contains('existing-${doc.id}'),
                  ),
              ],
            ),
          ),
          if (widget.existingDocuments.isEmpty)
            Text(
              'No existing documents',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          if (widget.removedCount > 0) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: ShapeDecoration(
                color: AppTheme.dangerColor.withAlpha(30),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: AppTheme.dangerColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${widget.removedCount} document${widget.removedCount == 1 ? '' : 's'} marked for removal',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ),
                  Text(
                    'will be deleted on save',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Upload Additional Documents',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: _pick,
          icon: const Icon(Icons.attach_file_rounded),
          label: const Text('Choose Files'),
        ),
        const SizedBox(height: 8),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final file in widget.newDocuments)...[
                FutureBuilder(
                  future: file.readAsBytes(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SkeletonLoaderCard(height: 80,);
                    }
                    else if (snapshot.connectionState == ConnectionState.done) {
                      return EmployeeLeaveDocumentTile(
                        fileName: file.name,
                        extension: file.extension ?? '',
                        subtitle: formatLeaveFileSize(file.lengthSync()),
                        trailingBadge: GenericChip(
                          label: 'New',
                          color: Colors.green,
                          fontSize: Theme.of(context).textTheme.labelMedium?.fontSize,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                        ),
                        localImageBytes: snapshot.data,
                        localImagePath: file.path,
                        onView: () => _viewNew(file),
                        onRemove: () => widget.onRemoveNew(file),
                        isOpening: _openingKeys.contains(
                          'new-${identityHashCode(file)}',
                        ),
                      );
                    }
                    else {
                      return const SizedBox.shrink();
                    }
                  }
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
