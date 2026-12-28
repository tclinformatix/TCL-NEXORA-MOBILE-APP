import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/procurementManagement/comparative_statement_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/procurementManagementProviders/comparative_statement_options.dart';
import '../../../repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// How a quotation is named where it is chosen: its supplier, then its number.
String quotationLabel(String supplierName, String quotationNo) =>
    quotationNo.isEmpty ? supplierName : '$supplierName ($quotationNo)';

/// Shows the form for a new statement and makes what it sends. Returns what the
/// server made, or null when nothing was made.
Future<ComparisonCreated?> showCreateComparison(
  BuildContext context, {
  required String companyId,
}) async {
  final repository = context.read<ComparativeStatementRepository>();
  ComparisonCreated? created;
  await showErpSheet<void>(
    context,
    CreateComparisonModal(
      repository: repository,
      companyId: companyId,
      onSave: ({required rfqId, required quotationIds, required notes}) async {
        try {
          created = await repository.create(
            rfqId: rfqId,
            quotationIds: quotationIds,
            notes: notes,
          );
          CustomToast.showToast(
            created!.comparisonNo.isEmpty
                ? 'Comparative statement created'
                : 'Comparative statement ${created!.comparisonNo} created',
            type: ToastType.success,
          );
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to create the comparative statement'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

/// Starts a statement over the submitted quotations of a published RFQ.
class CreateComparisonModal extends StatefulWidget {
  final ComparativeStatementRepository repository;
  final String companyId;
  final Future<bool> Function({
    required String rfqId,
    required List<String> quotationIds,
    required String notes,
  })
  onSave;

  const CreateComparisonModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.onSave,
  });

  @override
  State<CreateComparisonModal> createState() => _CreateComparisonModalState();
}

class _CreateComparisonModalState extends State<CreateComparisonModal> {
  late final ComparativeStatementOptions _options = ComparativeStatementOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _rfqSearch = DebouncedSearchController(
    (q) => _options.rfqs.search(q),
  );
  late final _quotationSearch = DebouncedSearchController(
    (q) => _options.quotations.search(q),
  );
  final _notes = TextEditingController();

  String? _rfqId;
  List<ComparableQuotation> _quotations = const [];

  @override
  void initState() {
    super.initState();
    _options.rfqs.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _rfqSearch.dispose();
    _quotationSearch.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Another RFQ has other quotations, so the choice starts again.
  void _chooseRfq(String? id) {
    if (id == _rfqId) return;
    setState(() {
      _rfqId = id;
      _quotations = const [];
    });
    _options.rfqId = id;
    if (id == null) {
      _options.quotations.reset();
    } else {
      _options.quotations.load();
    }
  }

  Future<bool> _submit() {
    final rfqId = _rfqId;
    if (rfqId == null) {
      return Future.value(_refuse('RFQ selection is required'));
    }
    if (_quotations.isEmpty) {
      return Future.value(
        _refuse('Please select at least one supplier quotation to compare.'),
      );
    }
    return widget.onSave(
      rfqId: rfqId,
      quotationIds: [for (final q in _quotations) q.id],
      notes: _notes.text.trim(),
    );
  }

  Widget _option(BuildContext context, ComparableQuotation q, bool selected) {
    final theme = Theme.of(context);
    return Row(
      spacing: 8,
      children: [
        Expanded(child: Text(q.supplierName, style: theme.textTheme.bodySmall)),
        Text(q.quotationNo, style: theme.textTheme.labelLarge),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final quotations = _options.quotations;
      return ErpFormSheet(
        icon: Icons.compare_arrows_rounded,
        title: 'Create Comparative Statement',
        submitLabel: 'Create',
        onSubmit: _submit,
        children: [
          ErpPickerField(
            picker: _options.rfqs,
            search: _rfqSearch,
            label: 'RFQ',
            hint: 'Select a request for quotation',
            icon: Icons.request_quote_outlined,
            isRequired: true,
            selectedId: _rfqId,
            onChanged: _chooseRfq,
          ),
          MultiSelectSearchableDropdown<ComparableQuotation>(
            key: ValueKey(_rfqId),
            label: 'Supplier Quotations to Compare',
            isRequired: true,
            hint: 'Select the quotations to compare',
            searchHint: 'Search quotations...',
            enabled: _rfqId != null,
            disabledHint: 'Select an RFQ first',
            options: quotations.items,
            selectedItems: _quotations,
            idOf: (q) => q.id,
            chipLabel: (q) => quotationLabel(q.supplierName, q.quotationNo),
            searchController: _quotationSearch,
            hasMore: quotations.hasMore,
            isLoadingMore: quotations.isLoadingMore,
            onLoadMore: quotations.loadMore,
            onChanged: (next) => setState(() => _quotations = next),
            optionBuilder: _option,
          ),
          CustomTextFormField(
            label: 'Recommendation Notes',
            hint: 'Enter recommendation notes...',
            controller: _notes,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      );
    },
  );
}

/// Gives one item to one supplier.
class AwardLineModal extends StatefulWidget {
  final ComparisonLine line;
  final ComparedQuotation quotation;
  final Future<bool> Function(String notes) onSave;

  const AwardLineModal({
    super.key,
    required this.line,
    required this.quotation,
    required this.onSave,
  });

  @override
  State<AwardLineModal> createState() => _AwardLineModalState();
}

class _AwardLineModalState extends State<AwardLineModal> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.emoji_events_outlined,
    title: 'Award Line Item',
    submitLabel: 'Award',
    onSubmit: () => widget.onSave(_notes.text.trim()),
    children: [
      _Summary('Item', widget.line.itemName),
      _Summary('Supplier', widget.quotation.supplierName),
      _Summary('Quotation', widget.quotation.quotationNo),
      CustomTextFormField(
        label: 'Award Notes',
        hint: 'Enter award notes...',
        controller: _notes,
        minLines: 2,
        maxLines: 4,
      ),
    ],
  );
}

/// Gives every item to one supplier's quotation.
class AwardAllModal extends StatefulWidget {
  final List<ComparedQuotation> quotations;
  final Future<bool> Function(String quotationId, String notes) onSave;

  const AwardAllModal({
    super.key,
    required this.quotations,
    required this.onSave,
  });

  @override
  State<AwardAllModal> createState() => _AwardAllModalState();
}

class _AwardAllModalState extends State<AwardAllModal> {
  final _notes = TextEditingController();
  String? _quotationId;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final id = _quotationId;
    if (id == null) {
      return Future.value(_refuse('Please select a supplier quotation'));
    }
    return widget.onSave(id, _notes.text.trim());
  }

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.emoji_events_outlined,
    title: 'Award All Items to One Supplier',
    submitLabel: 'Award All',
    onSubmit: _submit,
    children: [
      ErpChoiceField(
        label: 'Supplier Quotation',
        hint: 'Select a supplier quotation',
        icon: Icons.storefront_outlined,
        isRequired: true,
        choices: {
          for (final q in widget.quotations)
            q.id: quotationLabel(q.supplierName, q.quotationNo),
        },
        value: _quotationId,
        onChanged: (v) => setState(() => _quotationId = v),
      ),
      CustomTextFormField(
        label: 'Award Notes',
        hint: 'Enter award reasons/notes...',
        controller: _notes,
        minLines: 2,
        maxLines: 4,
      ),
    ],
  );
}

class _Summary extends StatelessWidget {
  final String label;
  final String value;

  const _Summary(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SizedBox(
          width: 90,
          child: Text(label, style: theme.textTheme.labelLarge),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

/// The purchase orders made from the statement's RFQ. Each opens its page
/// when [onOpen] is given.
class ComparisonOrdersModal extends StatelessWidget {
  final List<ComparisonOrder> orders;
  final void Function(String id)? onOpen;

  const ComparisonOrdersModal({super.key, required this.orders, this.onOpen});

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.receipt_long_outlined,
    title: 'Purchase Orders',
    submitLabel: 'Close',
    showSubmit: false,
    onSubmit: () async => true,
    children: [
      for (final order in orders)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text(order.poNo.isEmpty ? order.id : order.poNo),
          trailing: onOpen == null
              ? null
              : const Icon(Icons.chevron_right_rounded),
          onTap: onOpen == null ? null : () => onOpen!(order.id),
        ),
    ],
  );
}
