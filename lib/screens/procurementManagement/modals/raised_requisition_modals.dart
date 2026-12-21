import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/procurementManagement/raised_requisition_models.dart';
import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/procurementManagementProviders/raised_requisition_list_provider.dart';
import '../../../repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/erp/erp_widgets.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// Shows the raise form for [companyId] and raises what it sends. Returns what
/// came of it, or null when nothing was raised.
Future<RaiseResult?> showRaiseRequisition(
  BuildContext context, {
  required String companyId,
}) async {
  final repository = context.read<RaisedRequisitionRepository>();
  RaiseResult? raised;
  await showErpSheet<void>(
    context,
    RaiseRequisitionModal(
      repository: repository,
      companyId: companyId,
      onSave: (requisitionId, lineIds, remarks) async {
        try {
          raised = await repository.raise(
            requisitionId: requisitionId,
            lineIds: lineIds,
            remarks: remarks,
          );
          // Lines with no quantity are left out, which the user should hear.
          final skipped = raised!.skippedMessage;
          CustomToast.showToast(
            skipped == null
                ? 'Raised as ${raised!.raiseNo}'
                : 'Raised as ${raised!.raiseNo}. $skipped',
            type: skipped == null ? ToastType.success : ToastType.warning,
          );
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to raise the requisition'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return raised;
}

/// Claims an approved requisition, or some of its lines, for procurement.
class RaiseRequisitionModal extends StatefulWidget {
  final RaisedRequisitionRepository repository;
  final String companyId;

  /// Gets the requisition, the chosen lines (null for every line) and the
  /// remarks; answers whether it was raised.
  final Future<bool> Function(
    String requisitionId,
    List<String>? lineIds,
    String remarks,
  )
  onSave;

  const RaiseRequisitionModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.onSave,
  });

  @override
  State<RaiseRequisitionModal> createState() => _RaiseRequisitionModalState();
}

class _RaiseRequisitionModalState extends State<RaiseRequisitionModal> {
  late final RaisedRequisitionOptions _options = RaisedRequisitionOptions(
    widget.repository,
    companyId: widget.companyId,
  );

  late final _requisitionSearch = DebouncedSearchController(
    (q) => _options.requisitions.search(q),
  );
  final _remarks = TextEditingController();

  String? _requisitionId;
  bool _entire = true;

  /// Null until loaded, and after a failure.
  List<RequisitionLine>? _lines;
  bool _loadingLines = false;
  bool _linesFailed = false;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _options.requisitions.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _requisitionSearch.dispose();
    _remarks.dispose();
    super.dispose();
  }

  void _pickRequisition(String? id) {
    setState(() {
      _requisitionId = id;
      _lines = null;
      _linesFailed = false;
      _selected.clear();
    });
    if (id != null && !_entire) _loadLines();
  }

  void _pickMode(bool entire) {
    if (entire == _entire) return;
    setState(() => _entire = entire);
    if (!entire && _requisitionId != null && _lines == null) _loadLines();
  }

  Future<void> _loadLines() async {
    final requisition = _requisitionId;
    if (requisition == null) return;
    setState(() {
      _loadingLines = true;
      _linesFailed = false;
    });
    try {
      final all = await widget.repository.fetchRequisitionLines(
        companyId: widget.companyId,
        requisitionId: requisition,
      );
      // Another requisition was picked while this one loaded.
      if (!mounted || requisition != _requisitionId) return;
      // A line adjusted down to nothing cannot be raised.
      final lines = all.where((l) => l.quantity > 0).toList(growable: false);
      setState(() {
        _lines = lines;
        _selected.addAll([for (final line in lines) line.id]);
        _loadingLines = false;
      });
    } catch (_) {
      if (!mounted || requisition != _requisitionId) return;
      setState(() {
        _linesFailed = true;
        _loadingLines = false;
      });
    }
  }

  Future<bool> _submit() {
    final requisition = _requisitionId;
    if (requisition == null) {
      return Future.value(_refuse('Select an approved requisition'));
    }
    final lines = _lines;
    if (!_entire) {
      if (lines == null) {
        return Future.value(_refuse('Wait for the items to load'));
      }
      if (_selected.isEmpty) {
        return Future.value(_refuse('Select at least one item to raise'));
      }
    }
    return widget.onSave(
      requisition,
      _entire ? null : _selected.toList(growable: false),
      _remarks.text.trim(),
    );
  }

  Widget _segment(String label) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.brightness == Brightness.dark ? Colors.white : null,
        ),
      ),
    );
  }

  Widget _linePicker() {
    final lines = _lines;
    if (_loadingLines) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_linesFailed) {
      return Center(
        child: TextButton.icon(
          onPressed: _loadLines,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Failed to load the items. Retry'),
        ),
      );
    }
    if (lines == null) {
      return Text(
        'Select a requisition to choose its items.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    if (lines.isEmpty) {
      return Text(
        'This requisition has no items that can be raised.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    final all = _selected.length == lines.length;
    return Column(
      children: [
        CheckboxListTile(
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
        for (final line in lines)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('${line.lineNo}. ${line.itemName}'),
            subtitle: Text('${erpAmount(line.quantity)} ${line.unitSymbol}'),
            value: _selected.contains(line.id),
            onChanged: (checked) => setState(() {
              checked == true
                  ? _selected.add(line.id)
                  : _selected.remove(line.id);
            }),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => ErpFormSheet(
      icon: Icons.shopping_cart_checkout_rounded,
      title: 'Raise for PO',
      submitLabel: 'Raise Requisition',
      onSubmit: _submit,
      children: [
        ErpPickerField(
          picker: _options.requisitions,
          search: _requisitionSearch,
          label: 'Approved Requisition',
          hint: 'Select a requisition',
          icon: Icons.request_page_outlined,
          isRequired: true,
          selectedId: _requisitionId,
          onChanged: _pickRequisition,
        ),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<bool>(
            groupValue: _entire,
            children: {
              true: _segment('Entire requisition'),
              false: _segment('Selected items'),
            },
            onValueChanged: (value) {
              if (value != null) _pickMode(value);
            },
          ),
        ),
        if (!_entire) _linePicker(),
        CustomTextFormField(
          label: 'Remarks',
          hint: 'Optional note for procurement',
          controller: _remarks,
          minLines: 2,
          maxLines: 4,
        ),
      ],
    ),
  );
}

/// Edits a pending raise's remarks. Pops nothing; [onSave] answers whether it
/// saved.
class RaisedRemarksModal extends StatefulWidget {
  final String remarks;
  final Future<bool> Function(String remarks) onSave;

  const RaisedRemarksModal({
    super.key,
    required this.remarks,
    required this.onSave,
  });

  @override
  State<RaisedRemarksModal> createState() => _RaisedRemarksModalState();
}

class _RaisedRemarksModalState extends State<RaisedRemarksModal> {
  late final _remarks = TextEditingController(text: widget.remarks);

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final remarks = _remarks.text.trim();
    if (remarks == widget.remarks.trim()) {
      return Future.value(_refuse('Nothing has changed'));
    }
    return widget.onSave(remarks);
  }

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.edit_note_rounded,
    title: 'Edit Remarks',
    submitLabel: 'Save Changes',
    confirmSaveOf: 'raised requisition',
    onSubmit: _submit,
    children: [
      CustomTextFormField(
        label: 'Remarks',
        controller: _remarks,
        minLines: 3,
        maxLines: 6,
      ),
    ],
  );
}
