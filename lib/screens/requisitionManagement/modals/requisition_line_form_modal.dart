import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../models/requisitionManagement/requisition_utils_models.dart';
import '../../../providers/requisitionManagementProviders/requisition_line_form_provider.dart';
import '../../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/requisition_widgets.dart';

/// Add a line item to a requisition, or edit [line]. Saves through [onSave]
/// and stays open when that fails, so nothing typed is lost.
class RequisitionLineFormModal extends StatefulWidget {
  final RequisitionRepository repository;
  final String companyId;
  final String projectCode;
  final RequisitionLine? line;
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const RequisitionLineFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.projectCode,
    this.line,
    required this.onSave,
  });

  @override
  State<RequisitionLineFormModal> createState() =>
      _RequisitionLineFormModalState();
}

class _RequisitionLineFormModalState extends State<RequisitionLineFormModal> {
  late final RequisitionLineFormProvider _form = RequisitionLineFormProvider(
    repository: widget.repository,
    companyId: widget.companyId,
    projectCode: widget.projectCode,
    line: widget.line,
  );

  final _quantity = TextEditingController();
  final _price = TextEditingController();
  final _specification = TextEditingController();
  final _remarks = TextEditingController();
  late final DebouncedSearchController _projectWorkSearch;
  late final DebouncedSearchController _unitSearch;
  final _boqHeaderSearch = TextEditingController();
  final _boqLineSearch = TextEditingController();
  final _itemSearch = TextEditingController();

  bool _saving = false;

  bool get _isEdit => widget.line != null;

  static String _plain(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  @override
  void initState() {
    super.initState();
    _projectWorkSearch = DebouncedSearchController(_form.searchProjectWorks);
    _unitSearch = DebouncedSearchController(_form.searchUnits);

    final line = widget.line;
    if (line != null) {
      _quantity.text = _plain(line.quantity);
      _price.text = _plain(line.unitPrice);
      _specification.text = line.specification ?? '';
      _remarks.text = line.remarks ?? '';
      rememberFilterPick(
        _unitSearch,
        line.unitId,
        RequisitionOption(id: line.unitId, label: line.unitSymbol),
      );
      if (line.projectWorkId != null) {
        rememberFilterPick(
          _projectWorkSearch,
          line.projectWorkId,
          RequisitionOption(
            id: line.projectWorkId!,
            label: line.projectWorkName ?? 'Project work',
          ),
        );
      }
    }
    _quantity.addListener(_redraw);
    _price.addListener(_redraw);
    _form.load();
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _quantity.dispose();
    _price.dispose();
    _specification.dispose();
    _remarks.dispose();
    _projectWorkSearch.dispose();
    _unitSearch.dispose();
    _boqHeaderSearch.dispose();
    _boqLineSearch.dispose();
    _itemSearch.dispose();
    _form.dispose();
    super.dispose();
  }

  /// A picked item brings its unit and, when budgeted, its planned rate.
  void _pickItem(String? id) {
    _form.selectItem(id);
    final item = _form.item;
    if (item == null) return;
    if (item.unitId != null && item.unitLabel != null) {
      rememberFilterPick(
        _unitSearch,
        item.unitId,
        RequisitionOption(id: item.unitId!, label: item.unitLabel!),
      );
    }
    final rate = item.plannedRate;
    if (rate != null && rate > 0) _price.text = _plain(rate);
  }

  String? _problem() {
    final quantity = double.tryParse(_quantity.text);
    final price = double.tryParse(_price.text);
    if (!_isEdit) {
      if (_form.isBudgeted && _form.projectWorkId == null) {
        return 'Select a project work';
      }
      final item = _form.item;
      if (item == null) return 'Select an item';
      if (_form.isBudgeted && item.budgetLineId == null) {
        return 'This item has no budget line';
      }
    }
    if (quantity == null || quantity <= 0) {
      return 'Enter a quantity above zero';
    }
    if (_form.unitId == null) return 'Select a unit';
    // The server refuses a free line when adding, but not when editing.
    if (price == null || (!_isEdit && price <= 0)) {
      return 'Enter a unit price above zero';
    }
    return null;
  }

  Future<void> _save({required bool addAnother}) async {
    final problem = _problem();
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    setState(() => _saving = true);
    final saved = await widget.onSave({
      if (!_isEdit) 'requisition_item': _form.item!.id,
      if (!_isEdit && _form.isBudgeted)
        'boq_budgeting_line': _form.item!.budgetLineId,
      'requisition_item_type': _form.itemType,
      'project_work': _form.projectWorkId,
      'requisition_quantity': double.parse(_quantity.text),
      'unit': _form.unitId,
      'unit_price': double.parse(_price.text),
      'requisition_remarks': _remarks.text.trim(),
      'specification': _specification.text.trim(),
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) return;
    if (!addAnother) {
      Navigator.pop(context);
      return;
    }
    // The next line is usually from the same place: keep the cascade.
    _form.selectItem(null);
    _itemSearch.clear();
    _quantity.clear();
    _price.clear();
    _specification.clear();
    _remarks.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _form,
      builder: (context, _) {
        final loading = _form.status == DataUiStatus.loading;
        return RequisitionSheetFrame(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: _isEdit ? Icons.edit_rounded : Icons.playlist_add_rounded,
              title: _isEdit ? 'Edit Line Item' : 'Add Line Item',
              onClose: () => Navigator.pop(context),
            ),
            SliverList.list(
              children: [
                const SizedBox(height: 8),
                if (_form.error != null) ...[
                  Text(
                    _form.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (_isEdit)
                  _fixedItem()
                else
                  CupertinoSlidingSegmentedControl<String>(
                    groupValue: _form.itemType,
                    children: const {
                      RequisitionLineFormProvider.budgeted: Text('Budgeted'),
                      RequisitionLineFormProvider.general: Text('General'),
                    },
                    onValueChanged: (type) {
                      if (type == null) return;
                      _itemSearch.clear();
                      _form.selectItemType(type);
                    },
                  ),
                const SizedBox(height: 12),
                if (!_isEdit && _form.isBudgeted) ...[
                  _projectWorkField(loading, isRequired: true),
                  const SizedBox(height: 12),
                  _listField(
                    label: 'BOQ',
                    icon: Icons.list_alt_rounded,
                    options: _form.boqHeaders,
                    selected: _form.boqHeaderId,
                    search: _boqHeaderSearch,
                    isLoading: _form.loadingBoq,
                    enabled: _form.projectWorkId != null,
                    disabledHint: 'Select a project work first',
                    onChanged: _form.selectBoqHeader,
                  ),
                  const SizedBox(height: 12),
                  _listField(
                    label: 'BOQ Line',
                    icon: Icons.segment_rounded,
                    options: _form.boqLines,
                    selected: _form.boqLineId,
                    search: _boqLineSearch,
                    isLoading: _form.loadingBoq,
                    enabled: _form.boqHeaderId != null,
                    disabledHint: 'Select a BOQ first',
                    onChanged: _form.selectBoqLine,
                  ),
                  const SizedBox(height: 12),
                ],
                if (!_isEdit) ...[
                  EntityFilterDropdown<RequisitionItemOption>(
                    label: 'Item',
                    icon: Icons.inventory_2_outlined,
                    isRequired: true,
                    defaultValue: 'Select Item',
                    items: _form.items,
                    displayText: (i) => i.label,
                    idOf: (i) => i.id,
                    selectedId: _form.item?.id,
                    searchController: _itemSearch,
                    searchHint: 'Search items',
                    filterLocally: true,
                    isLoading: _form.loadingItems,
                    enabled: !_form.isBudgeted || _form.boqLineId != null,
                    disabledHint: 'Select a BOQ line first',
                    onChanged: (id) => _pickItem(id as String?),
                  ),
                  const SizedBox(height: 12),
                ],
                // For a general item the project work is an optional tag.
                if (!_form.isBudgeted) ...[
                  _projectWorkField(loading),
                  const SizedBox(height: 12),
                ],
                if (_form.budget != null) ...[
                  RequisitionBudgetPanel(
                    budget: _form.budget!,
                    quantity: double.tryParse(_quantity.text),
                    price: double.tryParse(_price.text),
                    // An edited line is already counted in "committed".
                    alreadyRequested: widget.line?.quantity ?? 0,
                  ),
                  const SizedBox(height: 12),
                ],
                CustomTextFormField(
                  controller: _quantity,
                  label: 'Quantity',
                  hint: '0',
                  isRequired: true,
                  textInputType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,3}'),
                    ),
                  ],
                  maxLines: 1,
                ),
                const SizedBox(height: 12),
                EntityFilterDropdown<RequisitionOption>(
                  label: 'Unit',
                  icon: Icons.straighten_rounded,
                  isRequired: true,
                  defaultValue: 'Select Unit',
                  items: _form.units.items,
                  displayText: (u) => u.label,
                  idOf: (u) => u.id,
                  selectedId: _form.unitId,
                  searchController: _unitSearch,
                  searchHint: 'Search units',
                  isLoading: loading,
                  hasMore: _form.units.hasMore,
                  isLoadingMore: _form.units.isLoadingMore,
                  onLoadMore: _form.loadMoreUnits,
                  onChanged: (id) => _form.selectUnit(id as String?),
                ),
                const SizedBox(height: 12),
                CustomTextFormField(
                  controller: _price,
                  label: 'Unit Price',
                  hint: '0.00',
                  isRequired: true,
                  textInputType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  maxLines: 1,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Line total: ${requisitionMoney((double.tryParse(_quantity.text) ?? 0) * (double.tryParse(_price.text) ?? 0))}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                CustomTextFormField(
                  controller: _specification,
                  label: 'Specification',
                  hint: 'Brand, grade, size...',
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                CustomTextFormField(
                  controller: _remarks,
                  label: 'Remarks',
                  hint: 'Optional',
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _saving ? null : () => _save(addAnother: false),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isEdit ? 'Save Changes' : 'Add Item'),
                ),
                if (!_isEdit)
                  TextButton(
                    onPressed: _saving ? null : () => _save(addAnother: true),
                    child: const Text('Add and Start Another'),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _fixedItem() {
    final line = widget.line!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(
          line.itemName,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          [
            line.itemSku,
            line.itemTypeDisplay,
            if (line.isBudgeted) ?line.projectWorkName,
          ].where((s) => s.isNotEmpty).join(' · '),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _projectWorkField(bool loading, {bool isRequired = false}) =>
      EntityFilterDropdown<RequisitionOption>(
        label: 'Project Work',
        icon: Icons.construction_rounded,
        isRequired: isRequired,
        defaultValue: isRequired ? 'Select Project Work' : 'None',
        items: _form.projectWorks.items,
        displayText: (w) => w.label,
        idOf: (w) => w.id,
        selectedId: _form.projectWorkId,
        searchController: _projectWorkSearch,
        searchHint: 'Search project works',
        isLoading: loading,
        hasMore: _form.projectWorks.hasMore,
        isLoadingMore: _form.projectWorks.isLoadingMore,
        onLoadMore: _form.loadMoreProjectWorks,
        onChanged: (id) {
          if (isRequired) _itemSearch.clear();
          _form.selectProjectWork(id as String?);
        },
      );

  Widget _listField({
    required String label,
    required IconData icon,
    required List<RequisitionOption> options,
    required String? selected,
    required TextEditingController search,
    required bool isLoading,
    required bool enabled,
    required String disabledHint,
    required ValueChanged<String?> onChanged,
  }) => EntityFilterDropdown<RequisitionOption>(
    label: label,
    icon: icon,
    isRequired: true,
    defaultValue: 'Select $label',
    items: options,
    displayText: (o) => o.label,
    idOf: (o) => o.id,
    selectedId: selected,
    searchController: search,
    filterLocally: true,
    isLoading: isLoading,
    enabled: enabled,
    disabledHint: disabledHint,
    onChanged: (id) => onChanged(id as String?),
  );
}

/// What the budget has left for an item, and how the entry compares with it.
class RequisitionBudgetPanel extends StatelessWidget {
  final RequisitionBudgetStats budget;
  final double? quantity;
  final double? price;

  /// Quantity of this line already counted as committed.
  final double alreadyRequested;

  const RequisitionBudgetPanel({
    super.key,
    required this.budget,
    this.quantity,
    this.price,
    this.alreadyRequested = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = budget.unit == null ? '' : ' ${budget.unit}';
    String amount(double? v) =>
        v == null ? '—' : '${requisitionQuantity(v)}$unit';

    final remaining = budget.remainingQuantity;
    final overBy = remaining == null || quantity == null
        ? 0.0
        : quantity! - alreadyRequested - remaining;
    final rate = budget.plannedRate;
    final priceGap = rate == null || rate <= 0 || price == null
        ? null
        : (price! - rate) / rate * 100;

    Widget figure(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            children: [
              figure('Budget', amount(budget.budgetQuantity)),
              figure('Committed', amount(budget.committedQuantity)),
              figure('Remaining', amount(remaining)),
            ],
          ),
          if (rate != null)
            Text(
              'Budget rate: ${requisitionMoney(rate)}'
              '${priceGap == null || priceGap.abs() < 0.05 ? '' : ' · your price is ${priceGap.abs().toStringAsFixed(1)}% ${priceGap > 0 ? 'above' : 'below'}'}',
              style: theme.textTheme.bodySmall,
            ),
          if (overBy > 0)
            Text(
              'Over the remaining budget by ${amount(overBy)}. '
              'It can still be requested.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
        ],
      ),
    );
  }
}
