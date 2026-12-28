import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/requisition_widgets.dart';

/// Confirms raising for a purchase order. Pops the remarks (may be empty), or
/// null when cancelled.
Future<String?> showRaiseForPoDialog(
  BuildContext context, {
  required String subtitle,
}) => showAppDialog<String>(
  context: context,
  builder: (_) => _RaiseForPoDialog(subtitle: subtitle),
);

class _RaiseForPoDialog extends StatefulWidget {
  final String subtitle;

  const _RaiseForPoDialog({required this.subtitle});

  @override
  State<_RaiseForPoDialog> createState() => _RaiseForPoDialogState();
}

class _RaiseForPoDialogState extends State<_RaiseForPoDialog> {
  final _remarks = TextEditingController();

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ActionConfirmationDialog(
    icon: Icons.shopping_cart_checkout_rounded,
    primaryColor: Colors.indigo,
    title: 'Raise for PO',
    subtitle: widget.subtitle,
    content: CustomTextFormField(
      controller: _remarks,
      label: 'Remarks',
      hint: 'Optional note for procurement',
      minLines: 2,
      maxLines: 4,
    ),
    isIrreversible: false,
    confirmLabel: 'Raise',
    confirmIcon: Icons.check_rounded,
    onConfirm: () => Navigator.pop(context, _remarks.text.trim()),
  );
}

/// Picks which of a requisition's lines to raise, from a list that only has the
/// requisition itself. Pops their ids, with null meaning all of them.
class RequisitionLinePickerModal extends StatefulWidget {
  final Future<List<RequisitionLine>> Function() fetchLines;

  const RequisitionLinePickerModal({super.key, required this.fetchLines});

  @override
  State<RequisitionLinePickerModal> createState() =>
      _RequisitionLinePickerModalState();
}

class _RequisitionLinePickerModalState
    extends State<RequisitionLinePickerModal> {
  /// Null while loading and after a failure.
  List<RequisitionLine>? _lines;
  bool _failed = false;
  int _total = 0;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final all = await widget.fetchLines();
      if (!mounted) return;
      // A line adjusted down to nothing cannot be ordered.
      final lines = all.where((l) => l.quantity > 0).toList(growable: false);
      setState(() {
        _total = all.length;
        _lines = lines;
        _selected.addAll([for (final l in lines) l.id]);
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = _lines;
    return RequisitionSheetFrame(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.shopping_cart_checkout_rounded,
          title: 'Raise for PO',
          onClose: () => Navigator.pop(context),
        ),
        if (_failed)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Failed to load the items. Retry'),
              ),
            ),
          )
        else if (lines == null)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (lines.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('There are no items to raise.')),
          )
        else
          ..._picker(lines),
      ],
    );
  }

  List<Widget> _picker(List<RequisitionLine> lines) {
    final all = _selected.length == lines.length;
    return [
      SliverToBoxAdapter(
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('All items'),
          subtitle: const Text('Each item can be raised only once'),
          value: all ? true : (_selected.isEmpty ? false : null),
          tristate: true,
          onChanged: (_) => setState(() {
            all
                ? _selected.clear()
                : _selected.addAll([for (final l in lines) l.id]);
          }),
        ),
      ),
      SliverList.builder(
        itemCount: lines.length,
        itemBuilder: (context, index) {
          final line = lines[index];
          return CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('${line.lineNo}. ${line.itemName}'),
            subtitle: Text(
              '${requisitionQuantity(line.quantity)} ${line.unitSymbol}',
            ),
            value: _selected.contains(line.id),
            onChanged: (checked) => setState(() {
              checked == true
                  ? _selected.add(line.id)
                  : _selected.remove(line.id);
            }),
          );
        },
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        sliver: SliverToBoxAdapter(
          child: ElevatedButton(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(context, (
                    lineIds: all && lines.length == _total
                        ? null
                        : _selected.toList(),
                  )),
            child: Text('Continue with ${_selected.length}'),
          ),
        ),
      ),
    ];
  }
}

/// Confirms putting [lines] on today's summary. Pops the chosen header type.
class AddToSummaryModal extends StatefulWidget {
  final List<RequisitionLine> lines;
  final Future<Map<String, String>> Function() fetchHeaderTypes;

  const AddToSummaryModal({
    super.key,
    required this.lines,
    required this.fetchHeaderTypes,
  });

  @override
  State<AddToSummaryModal> createState() => _AddToSummaryModalState();
}

class _AddToSummaryModalState extends State<AddToSummaryModal> {
  Map<String, String> _types = const {};
  String? _selected;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final types = await widget.fetchHeaderTypes();
      if (!mounted) return;
      setState(() {
        _types = types;
        if (types.length == 1) _selected = types.keys.single;
        _failed = types.isEmpty;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RequisitionSheetFrame(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.playlist_add_check_rounded,
          title: 'Add to Summary',
          onClose: () => Navigator.pop(context),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(top: 12),
          sliver: SliverToBoxAdapter(
            child: Text(
              "These go on today's summary:",
              style: theme.textTheme.bodySmall,
            ),
          ),
        ),
        SliverList.builder(
          itemCount: widget.lines.length,
          itemBuilder: (context, index) {
            final line = widget.lines[index];
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      '${line.lineNo}. ${line.itemName}',
                      style: theme.cardValue,
                    ),
                  ),
                  Text(
                    '${requisitionQuantity(line.quantity)} ${line.unitSymbol}',
                    style: theme.cardDetail,
                  ),
                ],
              ),
            );
          },
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          sliver: SliverList.list(
            children: [
              if (_failed)
                TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Could not load header types. Retry'),
                )
              else
                EntityFilterDropdown<MapEntry<String, String>>(
                  label: 'Header Type',
                  icon: Icons.category_outlined,
                  isRequired: true,
                  isLoading: _loading,
                  defaultValue: 'Select Header Type',
                  items: _types.entries.toList(growable: false),
                  displayText: (e) => e.value,
                  idOf: (e) => e.key,
                  selectedId: _selected,
                  onChanged: (id) => setState(() => _selected = id as String?),
                ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _selected == null
                    ? null
                    : () => Navigator.pop(context, _selected),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Add to Summary'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

typedef QuantityAdjustmentRequest = ({
  Map<String, double> quantities,
  String reason,
});

/// A signatory lowering requested quantities while approving. Pops the changed
/// lines and the reason.
class AdjustQuantitiesModal extends StatefulWidget {
  final List<RequisitionLine> lines;

  const AdjustQuantitiesModal({super.key, required this.lines});

  @override
  State<AdjustQuantitiesModal> createState() => _AdjustQuantitiesModalState();
}

class _AdjustQuantitiesModalState extends State<AdjustQuantitiesModal> {
  late final Map<String, TextEditingController> _quantities = {
    for (final line in widget.lines)
      line.id: TextEditingController(text: _plain(line.quantity)),
  };
  final _reason = TextEditingController();

  static String _plain(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  /// The most a line can be set to: what was originally asked for.
  static double _limit(RequisitionLine line) =>
      line.requestedQuantity ?? line.quantity;

  @override
  void dispose() {
    for (final controller in _quantities.values) {
      controller.dispose();
    }
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final changes = <String, double>{};
    for (final line in widget.lines) {
      final value = double.tryParse(_quantities[line.id]!.text);
      if (value != null && value == line.quantity) continue;
      if (value == null || value <= 0 || value > _limit(line)) {
        CustomToast.showToast(
          'Line ${line.lineNo}: enter more than 0 and at most '
          '${requisitionQuantity(_limit(line))}',
          type: ToastType.warning,
        );
        return;
      }
      changes[line.id] = value;
    }
    final problem = changes.isEmpty
        ? 'Change at least one quantity'
        : _reason.text.trim().isEmpty
        ? 'Give a reason for the change'
        : null;
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop<QuantityAdjustmentRequest>(context, (
      quantities: changes,
      reason: _reason.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RequisitionSheetFrame(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.tune_rounded,
          title: 'Adjust Quantities',
          onClose: () => Navigator.pop(context),
        ),
        SliverList.builder(
          itemCount: widget.lines.length,
          itemBuilder: (context, index) {
            final line = widget.lines[index];
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${line.lineNo}. ${line.itemName}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        Text(
                          'Requested ${requisitionQuantity(_limit(line))} '
                          '${line.unitSymbol}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: CustomTextFormField(
                      controller: _quantities[line.id]!,
                      label: 'Quantity',
                      hint: '0',
                      isDense: true,
                      maxLines: 1,
                      textInputType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,3}'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          sliver: SliverList.list(
            children: [
              CustomTextFormField(
                controller: _reason,
                label: 'Reason',
                hint: 'Why are the quantities changing?',
                isRequired: true,
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Save Adjustment'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Every quantity change signatories have made.
class QuantityAdjustmentHistoryModal extends StatefulWidget {
  final Future<List<RequisitionQuantityAdjustment>> Function() fetch;

  const QuantityAdjustmentHistoryModal({super.key, required this.fetch});

  @override
  State<QuantityAdjustmentHistoryModal> createState() =>
      _QuantityAdjustmentHistoryModalState();
}

class _QuantityAdjustmentHistoryModalState
    extends State<QuantityAdjustmentHistoryModal> {
  late Future<List<RequisitionQuantityAdjustment>> _future = widget.fetch();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RequisitionSheetFrame(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.tune_rounded,
          title: 'Quantity Adjustments',
          onClose: () => Navigator.pop(context),
        ),
        FutureBuilder(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: TextButton.icon(
                    onPressed: () => setState(() => _future = widget.fetch()),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Failed to load. Retry'),
                  ),
                ),
              );
            }
            final adjustments = snapshot.data!;
            if (adjustments.isEmpty) {
              return const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No quantities have been adjusted.')),
              );
            }
            return SliverList.separated(
              itemCount: adjustments.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final a = adjustments[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        '${a.lineNo}. ${a.itemName}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${requisitionQuantity(a.previousQuantity)} → '
                        '${requisitionQuantity(a.newQuantity)} ${a.unitSymbol}'
                        ' (requested ${requisitionQuantity(a.requestedQuantity)})',
                        style: theme.textTheme.bodyMedium,
                      ),
                      Text(a.reason, style: theme.textTheme.bodySmall),
                      Text(
                        '${a.adjustedByName} · '
                        '${requisitionDateTime(a.adjustedAt)} · Round ${a.round}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
