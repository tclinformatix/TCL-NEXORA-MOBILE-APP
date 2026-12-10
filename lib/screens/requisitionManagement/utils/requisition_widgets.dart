import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../utils/color_resolver.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/general/text_item_display_widgets.dart';

String requisitionDate(DateTime? date) =>
    date == null ? '—' : DateFormat('d MMM yyyy').format(date.toLocal());

String requisitionDateTime(DateTime? date) => date == null
    ? '—'
    : DateFormat('d MMM yyyy, h:mm a').format(date.toLocal());

String requisitionMoney(double amount) =>
    NumberFormat('#,##0.##').format(amount);

/// Quantities are stored to three decimals.
String requisitionQuantity(double quantity) =>
    NumberFormat('#,##0.###').format(quantity);

/// The `yyyy-MM-dd` the API takes.
String requisitionApiDate(DateTime date) =>
    DateFormat('yyyy-MM-dd').format(date);

String fulfilmentLabel(String status) => switch (status) {
  'FULLY_FULFILLED' => 'Fulfilled',
  'PARTIALLY_FULFILLED' => 'Partly Fulfilled',
  _ => 'Not Started',
};

/// One entry of a page's floating action button.
typedef RequisitionAction = ({
  IconData icon,
  Color color,
  String tooltip,
  VoidCallback onPressed,
});

/// A plain button for one action, an expanding one for several, null for none.
Widget? requisitionFab(List<RequisitionAction> actions) {
  if (actions.isEmpty) return null;
  if (actions.length == 1) {
    final action = actions.single;
    return FloatingActionButton(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: action.onPressed,
      tooltip: action.tooltip,
      child: Icon(action.icon),
    );
  }
  return ExpandableFab(
    children: [
      for (final action in actions)
        ActionButton(
          onPressed: action.onPressed,
          icon: action.icon,
          color: action.color,
          tooltip: action.tooltip,
        ),
    ],
  );
}

/// A search box whose text drives a server-side search, debounced. Give every
/// paged dropdown its own, owned by the `State` that hosts it.
class DebouncedSearchController extends TextEditingController {
  final void Function(String query) onSearch;
  Timer? _timer;
  String _last = '';

  DebouncedSearchController(this.onSearch) {
    addListener(_changed);
  }

  void _changed() {
    final query = text.trim();
    if (query == _last) return;
    _last = query;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), () => onSearch(query));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// A read-only field that opens the date picker, with a clear button.
class RequisitionDateField extends StatefulWidget {
  final String label;

  /// `yyyy-MM-dd`, or null when unset.
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool isDense;
  final DateTime? firstDate;

  const RequisitionDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isDense = false,
    this.firstDate,
  });

  @override
  State<RequisitionDateField> createState() => _RequisitionDateFieldState();
}

class _RequisitionDateFieldState extends State<RequisitionDateField> {
  late final TextEditingController _controller = TextEditingController(
    text: _display(widget.value),
  );

  static String _display(String? value) {
    final date = DateTime.tryParse(value ?? '');
    return date == null ? '' : requisitionDate(date);
  }

  @override
  void didUpdateWidget(RequisitionDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.text = _display(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final first = widget.firstDate ?? DateTime(2000);
    var initial = DateTime.tryParse(widget.value ?? '') ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(2100),
    );
    if (picked != null) widget.onChanged(requisitionApiDate(picked));
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextFormField(
      controller: _controller,
      label: widget.label,
      hint: 'Select date',
      isReadOnly: true,
      isDense: widget.isDense,
      maxLines: 1,
      prefixIcon: const Icon(Icons.event_rounded),
      suffixIcon: widget.value == null
          ? null
          : IconButton(
              tooltip: 'Clear ${widget.label}',
              onPressed: () => widget.onChanged(null),
              icon: const Icon(Icons.close_rounded),
            ),
      onTap: _pick,
    );
  }
}

class RequisitionStatusChip extends StatelessWidget {
  final String status;
  final String label;

  const RequisitionStatusChip({
    super.key,
    required this.status,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => GenericChip(
    label: label,
    color: ColorResolver.requisitionStatusColor(status),
  );
}

class RequisitionPriorityChip extends StatelessWidget {
  final String priority;
  final String label;

  const RequisitionPriorityChip({
    super.key,
    required this.priority,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => OutlinedChip(
    label: label,
    color: ColorResolver.requisitionPriorityColor(priority),
  );
}

/// The compact type scale of this feature's cards: a step below the app's
/// body styles, keeping their colours for the text that has to stand out.
extension RequisitionCardText on ThemeData {
  TextStyle? get cardTitle => textTheme.bodySmall?.copyWith(
    fontWeight: FontWeight.bold,
    color: textTheme.bodyMedium?.color,
  );

  TextStyle? get cardValue =>
      textTheme.bodySmall?.copyWith(color: textTheme.bodyMedium?.color);

  TextStyle? get cardDetail => textTheme.labelLarge;
}

/// One line of secondary text on a card, led by a small icon.
class RequisitionCardRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const RequisitionCardRow({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => IconLeadingRow(
    icon: icon,
    iconSize: 14,
    textChild: text,
    textStyle: Theme.of(context).cardDetail,
  );
}

/// One row of a requisition list.
class RequisitionCard extends StatelessWidget {
  final RequisitionListItem requisition;
  final VoidCallback onTap;

  /// The card's menu; null when the user can do nothing from here.
  final Widget? menu;

  const RequisitionCard({
    super.key,
    required this.requisition,
    required this.onTap,
    this.menu,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = requisition;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.requisitionNo, style: theme.cardTitle),
                          Text(
                            r.projectName,
                            style: theme.cardDetail,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  ?menu,
                  if (menu == null) const SizedBox(width: 8),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    RequisitionStatusChip(
                      status: r.status,
                      label: r.statusDisplay,
                    ),
                    RequisitionPriorityChip(
                      priority: r.priority,
                      label: r.priorityDisplay,
                    ),
                    if (r.raisedForPo)
                      const GenericChip(
                        label: 'Raised for PO',
                        color: Colors.indigo,
                      ),
                    if (r.fulfilmentStatus != 'NOT_STARTED')
                      GenericChip(
                        label: fulfilmentLabel(r.fulfilmentStatus),
                        color: Colors.teal,
                      ),
                  ],
                ),
              ),
              if (r.description != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    r.description!,
                    style: theme.cardDetail,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (r.requestedByName != null)
                RequisitionCardRow(
                  icon: Icons.person_outline_rounded,
                  text: 'Requested by ${r.requestedByName}',
                ),
              RequisitionCardRow(
                icon: Icons.event_rounded,
                text:
                    'Created ${requisitionDate(r.createdAt)}'
                    '${r.requiredByDate == null ? '' : ' · Required by ${requisitionDate(r.requiredByDate)}'}',
              ),
              if (r.purchaseOrderNos.isNotEmpty)
                RequisitionCardRow(
                  icon: Icons.receipt_long_rounded,
                  text: 'PO ${r.purchaseOrderNos.join(', ')}',
                ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${r.lineItemCount} item${r.lineItemCount == 1 ? '' : 's'}',
                      style: theme.cardDetail,
                    ),
                    Text(
                      requisitionMoney(r.totalAmount),
                      style: theme.cardTitle,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The frame every sheet of this feature uses, with the submit row at the end
/// of [slivers].
class RequisitionSheetFrame extends StatelessWidget {
  final List<Widget> slivers;

  const RequisitionSheetFrame({super.key, required this.slivers});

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
        child: CustomScrollView(slivers: slivers),
      ),
    );
  }
}

Future<T?> showRequisitionSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => child,
    );
