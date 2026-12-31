import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/audit_history_models.dart';
import '../../providers/common/erp_pickers.dart';
import '../../providers/common/erp_feature_provider.dart';
import '../../providers/common/paged_list.dart';
import '../../repositories/common/erp_api_repository.dart';
import '../../services/api_service.dart';
import '../../theme/app_status_colors.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../cards/standard_list_card.dart';
import '../dialogs/confirmation_dialogs.dart';
import '../filters/entity_filter_dropdown.dart';
import '../general/chips.dart';
import '../general/expandable_fab.dart';
import '../general/infinite_scroll.dart';
import '../general/modal_header_sliver_app_bar.dart';
import '../general/show_toast_message.dart';

// What a list card is given, so the pages that build [ErpCard]s need no import.
export '../cards/standard_list_card.dart' show CardDetail, CardStatus;
import '../../models/common/erp_utils_models.dart';

/// The chip of a record's active flag.
CardStatus erpActiveStatus(bool isActive) => isActive
    ? (label: 'Active', color: AppStatusColors.base(StatusTone.success))
    : (label: 'Inactive', color: AppStatusColors.base(StatusTone.neutral));

/// Said where the web leads to a page the app does not have yet.
void erpPageNotInApp(String page) => CustomToast.showToast(
  'The $page page is not in the app yet.',
  type: ToastType.info,
);

// ── Sheets and dialogs ──────────────────────────────────────────────────────

Future<T?> showErpSheet<T>(BuildContext context, Widget child) =>
    showAppSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => child,
    );

/// A form in a bottom sheet. [onSubmit] answers whether it saved; the sheet
/// closes only then, so a refused form keeps what was typed.
class ErpFormSheet extends StatefulWidget {
  final IconData icon;
  final String title;
  final String submitLabel;
  final List<Widget> children;
  final Future<bool> Function() onSubmit;

  /// Off while the form is not yet far enough along to be sent.
  final bool showSubmit;

  /// Set on a form that changes a record ("RFQ"): the user is asked before it
  /// is checked and sent, as on the web.
  final String? confirmSaveOf;

  const ErpFormSheet({
    super.key,
    required this.icon,
    required this.title,
    required this.submitLabel,
    required this.children,
    required this.onSubmit,
    this.showSubmit = true,
    this.confirmSaveOf,
  });

  @override
  State<ErpFormSheet> createState() => _AssetFormSheetState();
}

class _AssetFormSheetState extends State<ErpFormSheet> {
  bool _saving = false;

  Future<void> _submit() async {
    final record = widget.confirmSaveOf;
    if (record != null && !await confirmErpSave(context, record)) return;
    if (!mounted) return;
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
              if (widget.showSubmit)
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

Future<bool> confirmErpDelete(
  BuildContext context, {
  required String title,
  required String subtitle,
}) async =>
    await showAppDialog<bool>(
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
void showErpHistory(
  BuildContext context, {
  required ErpApiRepository repository,
  required String endpoint,
  required String title,
  required String name,
}) => showErpSheet<void>(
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
        _error = erpErrorText(e, 'Failed to load the history');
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
void showAllErpHistory(
  BuildContext context, {
  required String endpoint,
  required String model,
}) => showErpSheet<void>(
  context,
  AuditHistoryModal(
    baseEndpoint: endpoint,
    fallbackModelName: model,
    backend: BackendSource.erp,
  ),
);

// ── Page pieces ─────────────────────────────────────────────────────────────

/// An empty, error or "pick something first" state.
class ErpMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  /// A way out of an empty state, under the text.
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  const ErpMessage({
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

typedef ErpAction = ({IconData icon, String label, VoidCallback onTap});

/// A list card on the app's list-card layout ([StandardListCard]): the [tag]
/// (a code or number) top left with the [title] under it, the status top right,
/// a plain [subtitle], the [details] on a panel and, where the web table has
/// the column, a [footer].
class ErpCard extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// A short identifier in a chip, top left, such as an asset code.
  final String? tag;
  final Color tagColor;
  final CardStatus? status;
  final List<CardDetail> details;
  final String? footer;
  final List<Widget> footerChips;
  final VoidCallback? onTap;

  /// No menu is shown when empty.
  final List<ErpAction> actions;

  const ErpCard({
    super.key,
    required this.title,
    this.subtitle,
    this.tag,
    this.tagColor = AppTheme.secondaryColor,
    this.status,
    this.details = const [],
    this.footer,
    this.footerChips = const [],
    this.onTap,
    this.actions = const [],
    this.margin = StandardListCard.defaultMargin,
  });

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => StandardListCard(
    tag: tag == null || tag!.isEmpty
        ? null
        : GenericChip(label: tag!, color: tagColor),
    title: title,
    subtitle: subtitle == null || subtitle!.isEmpty ? null : subtitle,
    status: status,
    details: details,
    footer: footer,
    footerChips: footerChips,
    onTap: onTap,
    margin: margin,
    menu: actions.isEmpty
        ? null
        : PopupMenuButton<ErpAction>(
            tooltip: 'Actions for $title',
            padding: EdgeInsets.zero,
            onSelected: (action) => action.onTap(),
            itemBuilder: (_) => [
              for (final action in actions)
                PopupMenuItem(
                  value: action,
                  child: Row(
                    spacing: 8,
                    children: [Icon(action.icon, size: 18), Text(action.label)],
                  ),
                ),
            ],
          ),
  );
}

// ── Details tabs ────────────────────────────────────────────────────────────

/// One tab of a details page: its own floating button over a pull-to-refresh
/// scroll of [sliver]. A [header], such as a search field, stays above the
/// scroll; [paged] reads that list's next page as the end comes near.
class ErpDetailTab extends StatelessWidget {
  final String storageKey;
  final Future<void> Function() onRefresh;
  final Widget sliver;
  final Widget? fab;
  final Widget? header;
  final PagedList<Object?>? paged;

  const ErpDetailTab({
    super.key,
    required this.storageKey,
    required this.onRefresh,
    required this.sliver,
    this.fab,
    this.header,
    this.paged,
  });

  @override
  Widget build(BuildContext context) {
    Widget scroll = CustomScrollView(
      key: PageStorageKey(storageKey),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [sliver],
    );
    final list = paged;
    if (list != null) scroll = InfiniteScroll(list: list, child: scroll);
    Widget body = RefreshIndicator(onRefresh: onRefresh, child: scroll);
    final above = header;
    if (above != null) {
      body = Column(
        children: [
          above,
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: fab,
      body: body,
    );
  }
}

/// Cards from the top, with room under the last for the floating button.
Widget erpCardsSliver(List<Widget> children) => SliverPadding(
  padding: const EdgeInsets.only(top: 12, bottom: 88),
  sliver: SliverList.list(children: children),
);

/// An empty, error or loading state, in the middle of what is left.
Widget erpCentredSliver(Widget child) =>
    SliverFillRemaining(hasScrollBody: false, child: Center(child: child));

// ── Pickers ─────────────────────────────────────────────────────────────────

/// A dropdown over an [ErpPicker]. The caller listens to whatever owns the
/// picker, and keeps [search] for as long as the pick should be remembered.
class ErpPickerField extends StatelessWidget {
  final ErpPicker<ErpOption> picker;
  final TextEditingController search;
  final String label;
  final String hint;
  final IconData? icon;
  final String? selectedId;

  /// Shown for [selectedId] when it is not on a loaded page, as a saved value
  /// often is not.
  final ErpOption? known;

  final bool isRequired;
  final bool isDense;
  final bool enabled;
  final String? disabledHint;
  final double width;
  final ValueChanged<String?> onChanged;

  /// Loads the list when the menu opens, for a picker nothing loaded yet.
  final VoidCallback? onOpen;

  const ErpPickerField({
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
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final saved = known;
    return EntityFilterDropdown<ErpOption>(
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
      onOpen: onOpen,
      onChanged: (id) => onChanged(id as String?),
    );
  }
}

/// A dropdown over a handful of choices, keys to names.
class ErpChoiceField extends StatelessWidget {
  final String label;
  final String hint;
  final Map<String, String> choices;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool isRequired;
  final bool isDense;
  final IconData? icon;
  final double width;

  const ErpChoiceField({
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

/// A choice that is always one of a few, as a labelled segmented control.
/// [choices] are keys to names: at least two, [value] among them.
class ErpSegmentedField extends StatelessWidget {
  final String label;
  final Map<String, String> choices;
  final String value;
  final ValueChanged<String> onChanged;

  const ErpSegmentedField({
    super.key,
    required this.label,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<String>(
            groupValue: value,
            children: {
              for (final MapEntry(:key, value: name) in choices.entries)
                key: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    name,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      // The control's own text colour vanishes into the thumb.
                      color: theme.brightness == Brightness.dark
                          ? Colors.white
                          : null,
                    ),
                  ),
                ),
            },
            onValueChanged: (key) {
              if (key != null) onChanged(key);
            },
          ),
        ),
      ],
    );
  }
}

/// Asks before doing something. True when the user goes ahead.
Future<bool> confirmErpAction(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String confirmLabel,
  required IconData icon,
  required Color color,
  bool irreversible = false,
}) async =>
    await showAppDialog<bool>(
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

/// Asks before saving changes to a record, as the web's details pages do.
Future<bool> confirmErpSave(BuildContext context, String record) =>
    confirmErpAction(
      context,
      title: 'Save Changes',
      subtitle: 'Are you sure you want to save changes to this $record?',
      confirmLabel: 'Save',
      icon: Icons.save_outlined,
      color: AppTheme.primaryColor,
    );

// ── Formatting ──────────────────────────────────────────────────────────────

/// `2026-01-31` as "31 Jan 2026"; anything else as it came.
String erpDate(String? value) {
  if (value == null || value.isEmpty) return '—';
  final date = DateTime.tryParse(value);
  return date == null ? value : DateFormat('d MMM yyyy').format(date);
}

/// An ISO time as "31 Jan 2026, 3:05 PM" in local time; anything else as it
/// came.
String erpDateTime(String? value) {
  if (value == null || value.isEmpty) return '—';
  final time = DateTime.tryParse(value);
  return time == null
      ? value
      : DateFormat('d MMM yyyy, h:mm a').format(time.toLocal());
}

String erpMoney(double amount) => NumberFormat('#,##0.##').format(amount);

/// A reading, quantity or total to three places, as the web shows them; "—"
/// when there is none.
String erpQuantity(double? value, {int digits = 3}) =>
    value == null ? '—' : NumberFormat('#,##0.${'0' * digits}').format(value);

/// One button for one action, an expanding one for more.
Widget? erpFab(List<ActionButton> actions) {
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

String erpCount(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// `STRAIGHT_LINE` as "Straight Line", for when the server's own label for a
/// choice is not to hand.
String erpChoiceLabel(Map<String, String> choices, String? value) {
  if (value == null) return '—';
  return choices[value] ??
      value
          .split('_')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0]}${w.substring(1).toLowerCase()}')
          .join(' ');
}

/// A quantity to at most three places with no trailing zeros, as the web
/// shows them in lists: `4`, `2.5`, `1,250.125`.
String erpAmount(double value) => NumberFormat('#,##0.###').format(value);

/// The `yyyy-MM-dd` the API takes.
String erpApiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
