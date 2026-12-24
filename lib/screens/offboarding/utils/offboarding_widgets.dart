import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/offboarding/offboarding_common_models.dart';
import '../../../services/download_manager.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../leaveManagement/utils/employee_leave_document_tile.dart';
import '../../../utils/date_formats.dart';

// Building blocks of the offboarding features (resignations, terminations and
// their two notice policies): the formatters, the status colours, the message
// slivers, the document picker / tiles and the confirmation dialogs their
// screens share.

final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

/// "30 Sep 2026", or an em dash for no date.
String formatOffboardingDate(DateTime? date) =>
    date == null ? '—' : dateFormat('dd MMM yyyy').format(date);

/// "30 Sep 2026, 02:15 PM", or an em dash for no moment.
String formatOffboardingDateTime(DateTime? date) => date == null
    ? '—'
    : dateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());

/// "৳1,124,500.00"
String formatOffboardingAmount(double amount) => _amountFormat.format(amount);

/// "30 Days" / "1 Day".
String formatOffboardingDays(int? days) {
  if (days == null) return '—';
  return '$days ${days == 1 ? 'Day' : 'Days'}';
}

String offboardingOrDash(String? value) =>
    value == null || value.isEmpty ? '—' : value;

Color offboardingStatusColor(String status) => switch (status) {
  'draft' => AppStatusColors.base(StatusTone.neutral),
  'pending' => AppStatusColors.base(StatusTone.warning),
  'approved' => AppStatusColors.base(StatusTone.success),
  'rejected' => AppTheme.dangerColor,
  'cancelled' => AppStatusColors.base(StatusTone.neutral),
  _ => AppStatusColors.base(StatusTone.neutral),
};

/// The status chip every offboarding card and details header shows. [display] is
/// the label the row itself carries (`status_display`); the utils [labels] and
/// then the built-in names stand in when it is missing.
class OffboardingStatusChip extends StatelessWidget {
  final String status;
  final String? display;
  final Map<String, String>? labels;

  const OffboardingStatusChip({
    super.key,
    required this.status,
    this.display,
    this.labels,
  });

  @override
  Widget build(BuildContext context) {
    return SolidColorChip(
      label: display != null && display!.isNotEmpty
          ? display!
          : offboardingStatusLabel(status, labels),
      color: offboardingStatusColor(status),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

// ── Slivers ─────────────────────────────────────────────────────────────────

/// A centred message filling the rest of the screen (load errors, prompts).
class OffboardingMessageSliver extends StatelessWidget {
  final String message;

  const OffboardingMessageSliver({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// The empty list: "No Results Found" when [filtered], otherwise the feature's
/// own [title] and [emptyMessage], with an optional [action] (create).
class OffboardingEmptySliver extends StatelessWidget {
  final bool filtered;
  final IconData icon;
  final String title;
  final String emptyMessage;
  final Widget? action;

  const OffboardingEmptySliver({
    super.key,
    required this.filtered,
    required this.icon,
    required this.title,
    required this.emptyMessage,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(filtered ? Icons.search_off_rounded : icon, size: 60),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No Results Found' : title,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filtered ? 'Try adjusting your search or filters.' : emptyMessage,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
            if (action != null && !filtered) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

// ── Details cards ───────────────────────────────────────────────────────────

/// A free-text details card (reason details, comments, a policy's notes): the
/// text, or [emptyText] in italics when there is none.
Widget offboardingTextCard(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String title,
  required String? text,
  required String emptyText,
}) {
  final textTheme = Theme.of(context).textTheme;
  final hasText = text != null && text.isNotEmpty;
  return InfoCardDetailed(
    icon: icon,
    color: context.statusColors.readableGraphic(color),
    title: title,
    rows: [
      SizedBox(
        width: double.infinity,
        child: Text(
          hasText ? text : emptyText,
          style: hasText
              ? textTheme.bodySmall
              : textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
        ),
      ),
    ],
  );
}

/// "Name (ID)" employee card shared by the HR details pages.
Widget offboardingEmployeeCard(OffboardingEmployeeModel employee) {
  return InfoCardDetailed(
    icon: Icons.person_outline_rounded,
    color: AppTheme.secondaryColor,
    title: 'Employee',
    subtitle: employee.fullName.isEmpty ? null : employee.fullName,
    rows: [
      InfoRow(
        icon: Icons.badge_outlined,
        label: 'Employee ID',
        value: offboardingOrDash(employee.employeeId),
      ),
      InfoRow(
        icon: Icons.verified_user_outlined,
        label: 'Employee Status',
        value: offboardingOrDash(employee.status),
      ),
      InfoRow(
        icon: Icons.apartment_rounded,
        label: 'Department',
        value: offboardingOrDash(employee.department),
      ),
      InfoRow(
        icon: Icons.work_outline_rounded,
        label: 'Designation',
        value: offboardingOrDash(employee.designation),
      ),
    ],
  );
}

// ── Documents ───────────────────────────────────────────────────────────────

String _formatFileSize(int? bytes) {
  if (bytes == null) return 'Error reading size';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Lets the user pick one document and returns it when it is within the size
/// limit; an oversized file is rejected with a warning toast.
Future<PlatformFile?> pickOffboardingDocument() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: offboardingDocumentExtensions,
  );
  if (file == null) return null;
  final size = await file.length();
  if (size == null) {
    CustomToast.showToast('Failed to get file size', type: ToastType.error);
    return null;
  }
  if (size > offboardingDocumentMaxBytes) {
    CustomToast.showToast(
      '${file.name} exceeds the 10MB limit and was not added',
      type: ToastType.warning,
    );
    return null;
  }
  return file;
}

/// Opens a stored document from its URL, with the app's own messages for a missing
/// file. Returns once the viewer has been asked to open it.
Future<void> openOffboardingRemoteDocument(
  BuildContext context, {
  required String url,
  required String fileName,
}) async {
  try {
    await context.read<DownloadManager>().openRemoteFile(
      url: url,
      fileName: fileName,
    );
  } on DioException catch (e) {
    if (e.response?.statusCode == 404) {
      CustomToast.showToast(
        'Requested Document not found in server',
        type: ToastType.error,
      );
    } else {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    }
  } catch (_) {
    CustomToast.showToast('Unable to open document', type: ToastType.error);
  }
}

/// A stored document on a details page: its tile, opened from its URL.
class OffboardingRemoteDocumentTile extends StatefulWidget {
  final String url;
  final String fileName;

  const OffboardingRemoteDocumentTile({
    super.key,
    required this.url,
    required this.fileName,
  });

  @override
  State<OffboardingRemoteDocumentTile> createState() =>
      _OffboardingRemoteDocumentTileState();
}

class _OffboardingRemoteDocumentTileState
    extends State<OffboardingRemoteDocumentTile> {
  bool _opening = false;

  Future<void> _open() async {
    setState(() => _opening = true);
    await openOffboardingRemoteDocument(
      context,
      url: widget.url,
      fileName: widget.fileName,
    );
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    return EmployeeLeaveDocumentTile(
      fileName: widget.fileName,
      extension: employeeLeaveFileExtension(widget.fileName),
      networkImageUrl: widget.url,
      onView: _open,
      isOpening: _opening,
    );
  }
}

/// The document field of a create / edit form: the stored document (when editing),
/// the file picked in this session (replacing it) and the button that picks one.
/// The form owns the picked file ([value]) and is told when it changes.
class OffboardingDocumentField extends StatefulWidget {
  /// "Resignation Letter", "Supporting Document"…
  final String label;
  final String? existingUrl;
  final PlatformFile? value;
  final ValueChanged<PlatformFile?> onChanged;

  const OffboardingDocumentField({
    super.key,
    required this.label,
    this.existingUrl,
    required this.value,
    required this.onChanged,
  });

  @override
  State<OffboardingDocumentField> createState() =>
      _OffboardingDocumentFieldState();
}

class _OffboardingDocumentFieldState extends State<OffboardingDocumentField> {
  bool _openingExisting = false;
  bool _openingNew = false;

  Future<void> _pick() async {
    final file = await pickOffboardingDocument();
    if (file == null || !mounted) return;
    widget.onChanged(file);
  }

  Future<void> _openExisting() async {
    final url = widget.existingUrl;
    if (url == null) return;
    setState(() => _openingExisting = true);
    await openOffboardingRemoteDocument(
      context,
      url: url,
      fileName: offboardingFileName(url) ?? widget.label,
    );
    if (mounted) setState(() => _openingExisting = false);
  }

  Future<void> _openNew() async {
    final file = widget.value;
    if (file == null) return;
    setState(() => _openingNew = true);
    try {
      await context.read<DownloadManager>().openLocalFile(
        fileName: file.name,
        filePath: file.path,
        bytes: await file.readAsBytes(),
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingNew = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final existingUrl = widget.existingUrl;
    final existingName = offboardingFileName(existingUrl);
    final newFile = widget.value;
    final replacing = newFile != null && existingUrl != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.label, style: textTheme.labelLarge)),
            Text('PDF, DOC, JPG, PNG (Max 10MB)', style: textTheme.labelMedium),
          ],
        ),
        const SizedBox(height: 8),
        if (existingUrl != null)
          EmployeeLeaveDocumentTile(
            fileName: existingName ?? widget.label,
            extension: employeeLeaveFileExtension(existingName ?? ''),
            networkImageUrl: existingUrl,
            trailingBadge: GenericChip(
              label: replacing ? 'Will be replaced' : 'Existing',
              color: replacing
                  ? AppStatusColors.base(StatusTone.warning)
                  : AppStatusColors.base(StatusTone.info),
              fontSize: textTheme.labelMedium?.fontSize,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            ),
            onView: _openExisting,
            isOpening: _openingExisting,
          ),
        if (newFile != null)
          EmployeeLeaveDocumentTile(
            fileName: newFile.name,
            extension: newFile.extension ?? '',
            subtitle: _formatFileSize(newFile.lengthSync()),
            trailingBadge: GenericChip(
              label: 'New',
              color: AppStatusColors.base(StatusTone.success),
              fontSize: textTheme.labelMedium?.fontSize,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            ),
            localImagePath: newFile.path,
            onView: _openNew,
            onRemove: () => widget.onChanged(null),
            isOpening: _openingNew,
          ),
        OutlinedButton.icon(
          onPressed: _pick,
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(
            newFile != null || existingUrl != null
                ? 'Choose Another File'
                : 'Choose File',
          ),
        ),
      ],
    );
  }
}

// ── Confirmations ───────────────────────────────────────────────────────────

/// Asks before deleting, runs [onDelete] while the dialog stays up and closes it
/// with the outcome (a refusal is toasted by the provider). True when deleted.
Future<bool> confirmOffboardingDelete(
  BuildContext context, {
  required String title,
  required String message,
  Widget? content,
  required Future<bool> Function() onDelete,
}) async {
  var busy = false;
  final deleted = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => DeleteDialog(
      title: title,
      subtitle: message,
      content: content,
      isIrreversible: true,
      onDelete: () async {
        if (busy) return;
        busy = true;
        final ok = await onDelete();
        if (!dialogContext.mounted) return;
        Navigator.pop(dialogContext, ok);
      },
    ),
  );
  return deleted == true;
}

/// Asks before an irreversible workflow step (submit, cancel). True when
/// confirmed.
Future<bool> confirmOffboardingAction(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String title,
  required String message,
  required String confirmLabel,
  Widget? content,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: icon,
      primaryColor: color,
      title: title,
      subtitle: message,
      content: content,
      isIrreversible: true,
      confirmLabel: confirmLabel,
      confirmIcon: icon,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}
