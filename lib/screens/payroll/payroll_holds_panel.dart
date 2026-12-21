import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../providers/payrollProviders/payroll_holds_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'utils/payroll_disbursement_cards.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// Salary holds as a paginated, searchable list with a release selection mode:
/// the run page's **On Hold** tab, and the body of the company hold register.
/// Reads the [PayrollHoldsProvider] above it.
///
/// Releasing is a selection mode like every other bulk action: the FAB starts
/// it with nobody ticked, a long press starts it with that hold ticked, and
/// the bulk button asks for the note that says why the salary could be
/// released. Only a hold still in force can be ticked.
class PayrollHoldsPanel extends StatefulWidget {
  /// The register spans runs, so its cards name the run.
  final bool showRun;
  final String emptyMessage;

  /// Shown above the list, under the search field (the register's status chips).
  final Widget? header;

  const PayrollHoldsPanel({
    super.key,
    this.showRun = false,
    this.emptyMessage = 'No salary has been held.',
    this.header,
  });

  @override
  State<PayrollHoldsPanel> createState() => _PayrollHoldsPanelState();
}

class _PayrollHoldsPanelState extends State<PayrollHoldsPanel>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<PayrollHoldsProvider>();
      if (provider.listStatus == DataUiStatus.initial) provider.fetch();
    });
  }

  Future<void> _release(PayrollHoldsProvider provider) async {
    await showAppDialog<bool>(
      context: context,
      builder: (_) => PayrollReleaseHoldDialog(
        count: provider.selectedCount,
        onRelease: provider.releaseSelected,
      ),
    );
  }

  Widget? _buildFab(PayrollHoldsProvider provider) {
    if (!provider.canRelease) return null;
    if (provider.isSelectionMode) {
      return BulkActionBar(
        actions: [
          ElevatedButton.icon(
            onPressed: provider.hasSelection && !provider.releasing
                ? () => _release(provider)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.lock_open_rounded),
            label: Text('Release Selected (${provider.selectedCount})'),
          ),
        ],
      );
    }
    if (!provider.hasActiveHolds) return null;
    return FloatingActionButton(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: provider.startReleaseSelection,
      tooltip: 'Release Holds',
      child: const Icon(Icons.lock_open_rounded),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<PayrollHoldsProvider>();
    final status = provider.listStatus;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      floatingActionButton: _buildFab(provider),
      body: RefreshIndicator(
        onRefresh: () => provider.fetch(silent: true),
        child: InfiniteScroll(
          list: provider.list,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: PayrollSearchBar(
                  hint: widget.showRun
                      ? 'Search name, ID, reason or run...'
                      : 'Search name, ID or reason...',
                  initialText: provider.searchQuery,
                  onSearch: provider.handleSearch,
                ),
              ),
              if (widget.header != null)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(child: widget.header),
                ),
              if (provider.isSelectionMode)
                SliverToBoxAdapter(
                  child: SelectionModeBar(
                    selectedCount: provider.selectedCount,
                    selectableCount: provider.activeHolds.length,
                    onToggleSelectAll: provider.toggleSelectAllLoaded,
                    onCancel: provider.exitSelectionMode,
                  ),
                ),
              if (status == DataUiStatus.initial ||
                  status == DataUiStatus.loading)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 5, itemHeight: 120),
                )
              else if (status == DataUiStatus.error)
                PayrollListMessage(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load the holds',
                  message:
                      provider.listError ?? 'Failed to load the salary holds',
                  action: OutlinedButton.icon(
                    onPressed: () => provider.fetch(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                )
              else if (status == DataUiStatus.empty)
                PayrollListMessage(
                  icon: provider.searchQuery.isEmpty
                      ? Icons.verified_user_outlined
                      : Icons.search_off_rounded,
                  title: provider.searchQuery.isEmpty
                      ? 'Nothing On Hold'
                      : 'No Results Found',
                  message: provider.searchQuery.isEmpty
                      ? widget.emptyMessage
                      : 'No hold matches your search.',
                )
              else ...[
                SliverList.builder(
                  itemCount: provider.holds.length,
                  itemBuilder: (context, index) {
                    final hold = provider.holds[index];
                    return SelectableListItem(
                      isSelectionMode: provider.isSelectionMode,
                      onRangeSelect: () => provider.selectRangeTo(
                        provider.holds,
                        hold,
                        idOf: (e) => e.id,
                        isSelectable: (e) => e.isActive,
                        select: provider.toggleHold,
                      ),
                      isSelected: provider.isSelected(hold.id),
                      isSelectable: hold.isActive,
                      onLongPress:
                          provider.canRelease &&
                              hold.isActive &&
                              !provider.isSelectionMode
                          ? () => provider.startReleaseSelection(hold)
                          : null,
                      onToggleSelected: () => provider.toggleHold(hold),
                      child: PayrollHoldCard(
                        hold: hold,
                        showRun: widget.showRun,
                      ),
                    );
                  },
                ),
                PagedListFooter(list: provider.list),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for the note that says why the ticked salaries could be released.
/// Releasing pays nobody: it only makes the salary payable again, so the next
/// disbursement batch can include it.
class PayrollReleaseHoldDialog extends StatefulWidget {
  final int count;

  /// Runs the release and answers whether it worked; the dialog stays open on
  /// a refusal so the note is not lost.
  final Future<bool> Function(String note) onRelease;

  const PayrollReleaseHoldDialog({
    super.key,
    required this.count,
    required this.onRelease,
  });

  @override
  State<PayrollReleaseHoldDialog> createState() =>
      _PayrollReleaseHoldDialogState();
}

class _PayrollReleaseHoldDialogState extends State<PayrollReleaseHoldDialog> {
  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    final released = await widget.onRelease(_note.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    if (released) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final plural = widget.count == 1 ? '' : 's';
    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.lock_open_rounded, size: 48),
      iconColor: Colors.green,
      title: Text(
        'Release Salary Hold$plural',
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(color: Colors.green),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Release ${widget.count} salary hold$plural? The salary becomes '
              'payable in the next disbursement batch.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _note,
              label: 'Release note',
              isRequired: true,
              hint: 'What resolved it — e.g. clearance form received',
              minLines: 2,
              maxLines: 4,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'A note is required to release a salary hold'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _busy
              ? null
              : () {
                  if (_formKey.currentState!.validate()) _confirm();
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.lock_open_rounded),
          label: const Text('Release'),
        ),
      ],
    );
  }
}

/// The register's status chips: On hold / Released / All.
class PayrollHoldStatusChips extends StatelessWidget {
  const PayrollHoldStatusChips({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollHoldsProvider>();
    const options = [
      (PayrollHoldStatus.active, 'On hold'),
      (PayrollHoldStatus.released, 'Released'),
      ('', 'All'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 4),
      child: Row(
        spacing: 8,
        children: [
          for (final (value, label) in options)
            ChoiceChip(
              label: Text(label),
              selected: provider.statusFilter == value,
              selectedColor: AppTheme.dangerColor.withAlpha(60),
              onSelected: (_) => provider.setStatusFilter(value),
            ),
          const Spacer(),
          Text(
            '${provider.totalHolds} hold(s)',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}
