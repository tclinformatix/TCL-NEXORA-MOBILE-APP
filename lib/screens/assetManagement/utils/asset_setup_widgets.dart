import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../modals/audit_history_by_id_modal.dart';
import '../../../modals/audit_history_modal.dart';
import '../../../models/assetManagement/asset_setup_models.dart';
import '../../../models/audit_history_models.dart';
import '../../../providers/assetManagementProviders/asset_pickers.dart';
import '../../../providers/assetManagementProviders/asset_setup_provider.dart';
import '../../../repositories/assetManagementRepositories/asset_api_repository.dart';
import '../../../services/api_service.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';

// ── Sheets and dialogs ──────────────────────────────────────────────────────

Future<T?> showAssetSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => child,
    );

/// A form in a bottom sheet. [onSubmit] answers whether it saved; the sheet
/// closes only then, so a refused form keeps what was typed.
class AssetFormSheet extends StatefulWidget {
  final IconData icon;
  final String title;
  final String submitLabel;
  final List<Widget> children;
  final Future<bool> Function() onSubmit;

  const AssetFormSheet({
    super.key,
    required this.icon,
    required this.title,
    required this.submitLabel,
    required this.children,
    required this.onSubmit,
  });

  @override
  State<AssetFormSheet> createState() => _AssetFormSheetState();
}

class _AssetFormSheetState extends State<AssetFormSheet> {
  bool _saving = false;

  Future<void> _submit() async {
    setState(() => _saving = true);
    final saved = await widget.onSubmit();
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 8,
      ),
      child: CustomScrollView(
        shrinkWrap: true,
        slivers: [
          ModalHeaderSliverAppBar(
            icon: widget.icon,
            title: widget.title,
            onClose: () => Navigator.pop(context),
          ),
          SliverList.list(
            children: [
              const SizedBox(height: 12),
              for (final child in widget.children) ...[
                child,
                const SizedBox(height: 12),
              ],
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(widget.submitLabel),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmAssetDelete(
  BuildContext context, {
  required String title,
  required String subtitle,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => DeleteDialog(
        title: title,
        subtitle: subtitle,
        isIrreversible: true,
        onDelete: () => Navigator.pop(context, true),
      ),
    ) ??
    false;

// ── History ─────────────────────────────────────────────────────────────────

/// One record's history.
void showAssetHistory(
  BuildContext context, {
  required AssetApiRepository repository,
  required String endpoint,
  required String title,
  required String name,
}) => showAssetSheet<void>(
  context,
  _HistorySheet(
    fetch: () => repository.fetchHistory(endpoint),
    title: title,
    name: name,
  ),
);

class _HistorySheet extends StatefulWidget {
  final Future<AuditHistoryByIdResponse<Object>> Function() fetch;
  final String title;
  final String name;

  const _HistorySheet({
    required this.fetch,
    required this.title,
    required this.name,
  });

  @override
  State<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends State<_HistorySheet> {
  AuditHistoryByIdResponse<Object>? _data;
  DataUiStatus _status = DataUiStatus.loading;
  String? _error;

  Future<void> _load() async {
    setState(() => _status = DataUiStatus.loading);
    try {
      final data = await widget.fetch();
      if (!mounted) return;
      setState(() {
        _data = data;
        _status = DataUiStatus.loaded;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = assetErrorText(e, 'Failed to load the history');
        _status = DataUiStatus.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AuditHistoryByIdModal(
    fetchAuditHistory: _load,
    title: widget.title,
    moduleHeaderWidget: Text(
      widget.name,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
    data: _data,
    status: _status,
    error: _error,
  );
}

/// Every record's history for one kind.
void showAllAssetHistory(
  BuildContext context, {
  required String endpoint,
  required String model,
}) => showAssetSheet<void>(
  context,
  AuditHistoryModal(
    baseEndpoint: endpoint,
    fallbackModelName: model,
    backend: BackendSource.erp,
  ),
);

// ── Page pieces ─────────────────────────────────────────────────────────────

/// An empty, error or "pick something first" state.
class AssetMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  /// A way out of an empty state, under the text.
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  const AssetMessage({
    super.key,
    required this.icon,
    required this.text,
    this.onRetry,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Icon(icon, size: 40, color: theme.colorScheme.outline),
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          if (onAction != null)
            TextButton.icon(
              onPressed: onAction,
              icon: Icon(actionIcon),
              label: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

typedef AssetAction = ({IconData icon, String label, VoidCallback onTap});

/// A compact list card: a title, a line under it, chips and detail lines.
class AssetCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> chips;
  final List<(IconData, String)> lines;
  final VoidCallback? onTap;

  /// No menu is shown when empty.
  final List<AssetAction> actions;

  const AssetCard({
    super.key,
    required this.title,
    this.subtitle,
    this.chips = const [],
    this.lines = const [],
    this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          // Less above when there is a menu, which brings its own height.
          padding: EdgeInsets.fromLTRB(12, actions.isEmpty ? 8 : 4, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                        ),
                        if (subtitle != null)
                          Text(subtitle!, style: theme.textTheme.labelLarge),
                      ],
                    ),
                  ),
                  if (actions.isEmpty)
                    const SizedBox(width: 8)
                  else
                    SizedBox(
                      height: 28,
                      width: 32,
                      child: PopupMenuButton<AssetAction>(
                        tooltip: 'Actions for $title',
                        padding: EdgeInsets.zero,
                        iconSize: 20,
                        icon: const Icon(Icons.more_vert_rounded),
                        onSelected: (action) => action.onTap(),
                        itemBuilder: (_) => [
                          for (final action in actions)
                            PopupMenuItem(
                              value: action,
                              child: Row(
                                spacing: 8,
                                children: [
                                  Icon(action.icon, size: 18),
                                  Text(action.label),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
              if (chips.isNotEmpty)
                Wrap(spacing: 6, runSpacing: 4, children: chips),
              for (final (icon, text) in lines)
                Row(
                  spacing: 6,
                  children: [
                    Icon(icon, size: 14, color: theme.colorScheme.outline),
                    Expanded(
                      child: Text(text, style: theme.textTheme.labelLarge),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Details tabs ────────────────────────────────────────────────────────────

/// One tab of a details page: its own floating button over a pull-to-refresh
/// scroll of [sliver].
class AssetDetailTab extends StatelessWidget {
  final String storageKey;
  final Future<void> Function() onRefresh;
  final Widget sliver;
  final Widget? fab;

  const AssetDetailTab({
    super.key,
    required this.storageKey,
    required this.onRefresh,
    required this.sliver,
    this.fab,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    floatingActionButton: fab,
    body: RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        key: PageStorageKey(storageKey),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [sliver],
      ),
    ),
  );
}

/// Cards from the top, with room under the last for the floating button.
Widget assetCardsSliver(List<Widget> children) => SliverPadding(
  padding: const EdgeInsets.only(top: 12, bottom: 88),
  sliver: SliverList.list(children: children),
);

/// An empty, error or loading state, in the middle of what is left.
Widget assetCentredSliver(Widget child) =>
    SliverFillRemaining(hasScrollBody: false, child: Center(child: child));

// ── Pickers ─────────────────────────────────────────────────────────────────

/// A dropdown over an [AssetPicker]. The caller listens to whatever owns the
/// picker, and keeps [search] for as long as the pick should be remembered.
class AssetPickerField extends StatelessWidget {
  final AssetPicker<AssetOption> picker;
  final TextEditingController search;
  final String label;
  final String hint;
  final IconData? icon;
  final String? selectedId;

  /// Shown for [selectedId] when it is not on a loaded page, as a saved value
  /// often is not.
  final AssetOption? known;

  final bool isRequired;
  final bool isDense;
  final bool enabled;
  final String? disabledHint;
  final double width;
  final ValueChanged<String?> onChanged;

  const AssetPickerField({
    super.key,
    required this.picker,
    required this.search,
    required this.label,
    required this.hint,
    this.icon,
    required this.selectedId,
    this.known,
    this.isRequired = false,
    this.isDense = false,
    this.enabled = true,
    this.disabledHint,
    this.width = double.infinity,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final saved = known;
    return EntityFilterDropdown<AssetOption>(
      label: label,
      icon: icon,
      width: width,
      isDense: isDense,
      isRequired: isRequired,
      enabled: enabled,
      disabledHint: disabledHint,
      defaultValue: hint,
      items: [
        if (saved != null &&
            saved.id == selectedId &&
            picker.byId(selectedId) == null)
          saved,
        ...picker.items,
      ],
      displayText: (o) => o.label,
      idOf: (o) => o.id,
      selectedId: selectedId,
      searchController: search,
      searchHint: 'Search ${label.toLowerCase()}',
      hasMore: picker.hasMore,
      isLoadingMore: picker.isLoadingMore,
      onLoadMore: picker.loadMore,
      onChanged: (id) => onChanged(id as String?),
    );
  }
}

/// A dropdown over a handful of choices, keys to names.
class AssetChoiceField extends StatelessWidget {
  final String label;
  final String hint;
  final Map<String, String> choices;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool isRequired;
  final bool isDense;
  final IconData? icon;
  final double width;

  const AssetChoiceField({
    super.key,
    required this.label,
    required this.hint,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.isRequired = false,
    this.isDense = false,
    this.icon,
    this.width = double.infinity,
  });

  @override
  Widget build(BuildContext context) =>
      EntityFilterDropdown<MapEntry<String, String>>(
        label: label,
        icon: icon,
        width: width,
        isDense: isDense,
        isRequired: isRequired,
        defaultValue: hint,
        items: choices.entries.toList(growable: false),
        displayText: (e) => e.value,
        idOf: (e) => e.key,
        selectedId: value,
        filterLocally: true,
        onChanged: (v) => onChanged(v as String?),
      );
}

/// Asks before doing something. True when the user goes ahead.
Future<bool> confirmAssetAction(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String confirmLabel,
  required IconData icon,
  required Color color,
  bool irreversible = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => ActionConfirmationDialog(
        isIrreversible: irreversible,
        formKey: GlobalKey<FormState>(),
        icon: icon,
        primaryColor: color,
        title: title,
        subtitle: subtitle,
        confirmLabel: confirmLabel,
        confirmIcon: icon,
        onConfirm: () async => Navigator.pop(context, true),
      ),
    ) ??
    false;

// ── Formatting ──────────────────────────────────────────────────────────────

/// `2026-01-31` as "31 Jan 2026"; anything else as it came.
String assetDate(String? value) {
  if (value == null || value.isEmpty) return '—';
  final date = DateTime.tryParse(value);
  return date == null ? value : DateFormat('d MMM yyyy').format(date);
}

String assetMoney(double amount) => NumberFormat('#,##0.##').format(amount);

/// The colour of an asset's status.
Color assetStatusColor(String status) => switch (status) {
  'ACTIVE' => Colors.teal,
  'ASSIGNED' => Colors.indigo,
  'IDLE' => Colors.orange,
  'UNDER_MAINTENANCE' => Colors.deepOrange,
  'BREAKDOWN' || 'LOST' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The colour of an asset request's status key.
Color assetRequestStatusColor(String status) => switch (status) {
  'SUBMITTED' => Colors.blue,
  'APPROVED' => Colors.teal,
  'REJECTED' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The colour of a return request's status key.
Color assetReturnStatusColor(String status) => switch (status) {
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.teal,
  'REJECTED' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The colour of an allocation, by its name, such as "Waiting for Stock".
Color assetAllocationColor(String allocation) =>
    switch (allocation.toLowerCase()) {
      'assigned' => Colors.indigo,
      'waiting for stock' => Colors.orange,
      _ => Colors.blueGrey,
    };

/// One button for one action, an expanding one for more.
Widget? assetFab(List<ActionButton> actions) {
  if (actions.isEmpty) return null;
  if (actions.length == 1) {
    final action = actions.single;
    return FloatingActionButton(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      tooltip: action.tooltip,
      backgroundColor: action.color,
      onPressed: action.onPressed,
      child: Icon(action.icon),
    );
  }
  return ExpandableFab(children: actions);
}

String assetCount(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// `STRAIGHT_LINE` as "Straight Line", for when the server's own label for a
/// choice is not to hand.
String assetChoiceLabel(Map<String, String> choices, String? value) {
  if (value == null) return '—';
  return choices[value] ??
      value
          .split('_')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0]}${w.substring(1).toLowerCase()}')
          .join(' ');
}
