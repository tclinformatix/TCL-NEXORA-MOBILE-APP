import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/permissions/role_access_models.dart';
import '../../../providers/permissionProviders/bulk_access_controller.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/role_utils.dart';

/// The grant-all / revoke-all sheet: who, the options, a reason, what the dry
/// run says would happen, and the typed phrase when it targets everyone.
class BulkAccessSheet<P extends BulkPreview, C extends BulkAccessController<P>>
    extends StatefulWidget {
  /// The sheet owns the controller it creates.
  final C Function() createController;
  final bool canGrant;
  final bool canRevoke;

  /// "All roles", "3 employees".
  final String targetLabel;

  /// The picked names; empty to show the ones the dry run answers with.
  final List<String> names;

  /// How many are targeted, to count the names left out. Null: ask the dry run.
  final int? total;

  /// What the typed phrase affects: "all roles".
  final String everyone;
  final String revokeReasonHint;
  final String grantReasonHint;
  final List<Widget> Function(C controller) options;

  /// What the change would do, in a sentence or a few.
  final String Function(C controller, P preview) impact;
  final String nothingMessage;

  const BulkAccessSheet({
    super.key,
    required this.createController,
    required this.canGrant,
    required this.canRevoke,
    required this.targetLabel,
    required this.everyone,
    required this.revokeReasonHint,
    required this.grantReasonHint,
    required this.options,
    required this.impact,
    required this.nothingMessage,
    this.names = const [],
    this.total,
  });

  @override
  State<BulkAccessSheet<P, C>> createState() => _BulkAccessSheetState<P, C>();
}

class _BulkAccessSheetState<
  P extends BulkPreview,
  C extends BulkAccessController<P>
>
    extends State<BulkAccessSheet<P, C>> {
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  late final C _controller = widget.createController();

  @override
  void dispose() {
    _controller.dispose();
    _reason.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final operation = await _controller.submit();
    if (operation != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _controller.isRevoke
                    ? Icons.remove_moderator_outlined
                    : Icons.verified_user_outlined,
                title:
                    '${_controller.isRevoke ? 'Revoke' : 'Grant'} All Permissions',
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(children: _body(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _controller.preview;
    final revoke = _controller.isRevoke;
    final accent = revoke ? AppTheme.dangerColor : roleSuccessColor;
    final names = widget.names.isEmpty
        ? preview?.subjectNames ?? const <String>[]
        : widget.names;
    final total = widget.total ?? preview?.subjects ?? 0;
    final phrase = preview?.confirmationPhrase;

    return [
      if (widget.canGrant && widget.canRevoke) ...[
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<BulkAccessMode>(
            groupValue: _controller.mode,
            children: {
              for (final mode in BulkAccessMode.values)
                mode: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    mode.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.brightness == Brightness.dark
                          ? Colors.white
                          : null,
                    ),
                  ),
                ),
            },
            onValueChanged: (mode) {
              if (mode != null) _controller.setMode(mode);
            },
          ),
        ),
        const SizedBox(height: 16),
      ],
      Text(
        widget.targetLabel,
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      if (names.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          '${names.take(12).join(', ')}'
          '${total > 12 ? ' +${total - 12} more' : ''}',
          style: theme.textTheme.labelLarge,
        ),
      ],
      const SizedBox(height: 8),
      ...widget.options(_controller),
      const SizedBox(height: 8),
      CustomTextFormField(
        controller: _reason,
        label: revoke ? 'Reason' : 'Reason (optional)',
        isRequired: revoke,
        hint: revoke ? widget.revokeReasonHint : widget.grantReasonHint,
        onChanged: (value) => _controller.setReason(value ?? ''),
      ),
      const SizedBox(height: 16),
      if (_controller.error != null) ...[
        RoleNotice.text(
          color: AppTheme.dangerColor,
          icon: Icons.error_outline_rounded,
          message: _controller.error!,
        ),
        const SizedBox(height: 12),
      ],
      if (_controller.isPreviewing)
        const Center(child: CircularProgressIndicator())
      else if (preview != null) ...[
        RoleNotice.text(
          color: accent,
          icon: Icons.info_outline_rounded,
          message: preview.subjects == 0
              ? widget.nothingMessage
              : widget.impact(_controller, preview),
        ),
        if (preview.skipped.isNotEmpty) ...[
          const SizedBox(height: 12),
          RoleNotice(
            color: roleWarningColor,
            icon: Icons.skip_next_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${preview.skippedCount} skipped',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final item in preview.skipped.take(8))
                  Text('${item.name} — ${item.reason}'),
                if (preview.skippedCount > 8)
                  Text('…and ${preview.skippedCount - 8} more'),
              ],
            ),
          ),
        ],
      ],
      if (phrase != null) ...[
        const SizedBox(height: 12),
        CustomTextFormField(
          controller: _confirm,
          label: 'This affects ${widget.everyone}. Type "$phrase" to confirm',
          hint: phrase,
          onChanged: (value) => _controller.setConfirmText(value ?? ''),
        ),
      ],
      const SizedBox(height: 12),
      Text(
        'A restore point is saved first — you can undo this from Bulk '
        'Operations.',
        style: theme.textTheme.labelLarge,
      ),
      const SizedBox(height: 12),
      ElevatedButton.icon(
        onPressed: _controller.canSubmit ? _submit : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: revoke
              ? AppTheme.dangerColor
              : AppTheme.primaryColor,
          foregroundColor: Colors.white,
        ),
        icon: _controller.isSubmitting
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                revoke
                    ? Icons.remove_moderator_outlined
                    : Icons.verified_user_outlined,
              ),
        label: Text(_controller.mode.label),
      ),
    ];
  }
}
