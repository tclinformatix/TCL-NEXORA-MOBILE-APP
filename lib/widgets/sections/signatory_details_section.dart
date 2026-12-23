import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';
import '../../models/signatory_details_model.dart';
import '../../theme/app_status_colors.dart';
import 'signatory_history_page.dart';
import 'signatory_layer_cards.dart';
import 'signatory_modal_shell.dart';

export '../../models/signatory_details_model.dart'
    show HrmSignatoryDetails, SignatoryHistory, SignatoryTaskType;
export '../../providers/signatory_details_provider.dart'
    show SignatoryDecisions;

/// Opens [section] - a record's signatory chain - as a modal.
///
/// Every details screen reaches its signatories this way, from an icon in its
/// app bar. The modal's header carries the title, the chain's overall status and
/// (when the record has a [SignatoryDetailsSection.history]) a history button
/// that slides the earlier approval rounds over the chain *inside the same
/// modal*. Deciding closes the modal and refreshes the screen behind it.
Future<void> showSignatoryModal(
  BuildContext context,
  SignatoryDetailsSection section,
) {
  return showSignatorySheet(
    context,
    (_) => _SignatoryChainPage(section: section),
  );
}

/// The first page of the modal. The header above it (title, close) belongs to
/// the sheet; this only has to cover whatever it slides over.
class _SignatoryChainPage extends StatelessWidget {
  final SignatoryDetailsSection section;

  const _SignatoryChainPage({required this.section});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: signatoryModalBackground(context), child: section);
  }
}

/// The body of the signatory modal: a record's signatory chain - layers,
/// approvers, their comments - and the decisions the signed-in employee may
/// take. Open it with [showSignatoryModal].
///
/// Which buttons exist is the server's call alone: each entry arrives with
/// `can_approve` / `can_reject` / `can_override_*` already worked out for the
/// signed-in employee (who is up, whether lower layers rejected, whether the
/// override window is open). ERP's and HRM's endpoints check only that the
/// caller is signed in, so a feature permission would add nothing here - and
/// for ERP features it would have hidden the buttons for good, since no
/// approve / reject permission is declared for them.
///
/// What a decision *does* differs by flow, and is the one thing the
/// constructors choose: [SignatoryDetailsSection.erp], [.hrm] and [.custom]
/// (leave, whose chain is its own). [.viewOnly] is for a requester who watches
/// their own request's chain and decides nothing.
class SignatoryDetailsSection extends StatefulWidget {
  /// The modal's title, e.g. "Salary Advance Signatories".
  final String title;
  final Map<int, List<SignatoryDetailModel>> signatories;

  /// Reloads the screen behind the modal after a decision.
  final VoidCallback refreshData;

  /// The overall status the backend reported, if it does (HRM's
  /// `overall_status`). Without one, the last layer's status stands in.
  final String? reportedStatus;

  /// The record's earlier approval rounds, from its details response
  /// (`signatory_history`). Null when the feature has none, which hides the
  /// history button; an empty history shows an empty page.
  final SignatoryHistory? history;

  final bool _viewOnly;
  final SignatoryDecisions Function(BuildContext context) _decisions;

  /// A record decided on the ERP host (requisition, voucher, budget header).
  SignatoryDetailsSection.erp({
    super.key,
    required SignatoryTaskType taskType,
    required String taskObjectId,
    required this.title,
    required this.signatories,
    required this.refreshData,
    this.history,
  }) : reportedStatus = null,
       _viewOnly = false,
       _decisions = ((context) => SignatoryDecisions.erp(
         context.read<SignatoryDetailsProvider>(),
         taskType: taskType,
         taskObjectId: taskObjectId,
       ));

  /// A record decided through HRM's bridge (salary advance, investment,
  /// encashment, regularization, ...). [details] is its `signatory_details`.
  SignatoryDetailsSection.hrm({
    super.key,
    required HrmSignatoryDetails details,
    required this.title,
    required this.refreshData,
    this.history,
  }) : signatories = details.layers,
       reportedStatus = details.overallStatus,
       _viewOnly = false,
       _decisions = ((context) => SignatoryDecisions.hrm(
         context.read<SignatoryDetailsProvider>(),
         details: details,
       ));

  /// A chain with its own decision calls (leave).
  SignatoryDetailsSection.custom({
    super.key,
    required SignatoryDecisions decisions,
    required this.title,
    required this.signatories,
    required this.refreshData,
    this.reportedStatus,
    this.history,
  }) : _viewOnly = false,
       _decisions = ((_) => decisions);

  /// The chain with no decision buttons, whatever the entries say. For the
  /// requester's own page: they follow the request, they do not approve it.
  const SignatoryDetailsSection.viewOnly({
    super.key,
    required this.title,
    required this.signatories,
    this.reportedStatus,
    this.history,
  }) : refreshData = _doNothing,
       _viewOnly = true,
       _decisions = _noDecisions;

  static void _doNothing() {}

  static SignatoryDecisions _noDecisions(BuildContext context) =>
      throw StateError('A view-only signatory section never decides.');

  @override
  State<SignatoryDetailsSection> createState() =>
      _SignatoryDetailsSectionState();
}

class _SignatoryDetailsSectionState extends State<SignatoryDetailsSection> {
  final TextEditingController _commentsController = TextEditingController();

  /// A decision is in flight. Guards a second tap on the confirm button, which
  /// the dialog itself does not disable.
  bool _busy = false;

  @override
  void dispose() {
    _commentsController.dispose();
    super.dispose();
  }

  SignatoryDecision _decisionFor(
    SignatoryDecisions decisions,
    SignatoryAction action,
  ) {
    return switch (action) {
      SignatoryAction.approve => decisions.approve,
      SignatoryAction.reject => decisions.reject,
      SignatoryAction.overrideApprove => decisions.overrideApprove,
      SignatoryAction.overrideReject => decisions.overrideReject,
    };
  }

  void _confirm(SignatoryDetailModel entry, SignatoryAction action) {
    final decide = _decisionFor(widget._decisions(context), action);
    // Read now: the modal and this state are gone by the time a decision lands.
    final refresh = widget.refreshData;
    final closeModal = SignatoryModalScope.closeOf(context);
    final color = AppStatusColors.base(
      action.approving ? StatusTone.success : StatusTone.danger,
    );

    showAppDialog<void>(
      context: context,
      builder: (dialogContext) {
        final GlobalKey<FormState> formKey = GlobalKey<FormState>();

        return ActionConfirmationDialog(
          formKey: formKey,
          icon: action.approving
              ? Icons.check_circle_outline_rounded
              : Icons.close_rounded,
          primaryColor: color,
          title: action.label,
          subtitle:
              'Are you sure you want to ${action.verb} this signatory entry?',
          content: CustomTextFormField(
            controller: _commentsController,
            hint: action.commentRequired
                ? 'Comment is required *'
                : 'Write comment (optional)',
            validator: (value) {
              if (action.commentRequired &&
                  (value == null || value.trim().isEmpty)) {
                return 'Please enter a comment';
              }
              return null;
            },
          ),
          isIrreversible: true,
          confirmLabel: action.label,
          confirmIcon: action.approving
              ? Icons.check_rounded
              : Icons.close_rounded,
          onConfirm: () async {
            if (_busy) return;
            setState(() => _busy = true);
            final bool success;
            try {
              success = await decide(entry, _commentsController.text.trim());
            } finally {
              if (mounted) setState(() => _busy = false);
            }
            if (!success || !dialogContext.mounted) return;
            _commentsController.clear();
            Navigator.pop(dialogContext);
            // The chain behind this modal is now out of date, so close it and
            // reload the screen rather than leave stale buttons showing.
            closeModal?.call();
            await Future<void>.sync(refresh);
          },
          onCancel: () => _commentsController.clear(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final layers = widget.signatories.keys.toList();
    final resolvedLayers = layers.where((layerNo) {
      final entries = widget.signatories[layerNo] ?? const [];
      return entries.any((entry) {
        final status = entry.status.toLowerCase();
        return status == 'approved' || status == 'rejected';
      });
    }).length;
    final history = widget.history;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SignatoryModalHeader(
          title: Text(widget.title),
          chip: SignatoryStatusChip(
            signatoryOverallStatus(
              widget.signatories,
              reported: widget.reportedStatus,
            ),
          ),
          actionButton: history != null
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 26),
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SignatoryHistoryPage(
                          featureTitle: widget.title,
                          history: history,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.history_rounded),
                    label: const Text('History'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: TextStyle(
                        fontSize: Theme.of(
                          context,
                        ).textTheme.labelLarge?.fontSize,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      iconSize: Theme.of(context).textTheme.bodySmall?.fontSize,
                    ),
                  ),
                )
              : null,
          trailing: Text(
            '$resolvedLayers/${layers.length} layers',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        const SizedBox(height: 12),
        SignatoryLayerCards(
          layers: widget.signatories,
          busy: _busy,
          onAction: widget._viewOnly ? null : _confirm,
        ),
      ],
    );
  }
}
