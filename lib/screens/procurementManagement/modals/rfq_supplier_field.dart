import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/rfq_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/procurementManagementProviders/rfq_options.dart';
import '../../../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Picks the suppliers to ask. Once it is known what they are to quote, those
/// who can deliver the most of it come first, each marked with how much.
class RfqSupplierField extends StatefulWidget {
  final RfqRepository repository;
  final String companyId;

  /// What the RFQ is for: the raise, the purchase order, or the RFQ already
  /// made. With none, the plain supplier list is offered.
  final String? raisedId;
  final String? purchaseOrderId;
  final String? rfqId;

  final List<RfqVendor> selected;
  final ValueChanged<List<RfqVendor>> onChanged;

  const RfqSupplierField({
    super.key,
    required this.repository,
    required this.companyId,
    this.raisedId,
    this.purchaseOrderId,
    this.rfqId,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<RfqSupplierField> createState() => _RfqSupplierFieldState();
}

class _RfqSupplierFieldState extends State<RfqSupplierField> {
  late final RfqOptions _options = RfqOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _search = DebouncedSearchController(_onSearch);

  /// Every supplier ranked by the server; null when nothing was matched, and
  /// the paged list is offered instead.
  List<RfqVendor>? _ranked;
  bool _matching = false;
  bool _onlyCapable = false;
  String _query = '';
  int _matches = 0;

  @override
  void initState() {
    super.initState();
    _match();
  }

  @override
  void didUpdateWidget(RfqSupplierField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.raisedId != widget.raisedId ||
        oldWidget.purchaseOrderId != widget.purchaseOrderId ||
        oldWidget.rfqId != widget.rfqId) {
      _match();
    }
  }

  @override
  void dispose() {
    _options.dispose();
    _search.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.rfqId != null;

  Future<void> _match() async {
    final match = ++_matches;
    _ranked = null;
    if (widget.raisedId == null &&
        widget.purchaseOrderId == null &&
        widget.rfqId == null) {
      _matching = false;
      await _options.suppliers.load();
      return;
    }
    _matching = true;
    try {
      final ranked = await widget.repository.fetchCapableVendors(
        companyId: widget.companyId,
        raisedId: widget.raisedId,
        purchaseOrderId: widget.purchaseOrderId,
        rfqId: widget.rfqId,
      );
      if (!mounted || match != _matches) return;
      setState(() {
        _ranked = ranked;
        _matching = false;
      });
    } catch (e) {
      if (!mounted || match != _matches) return;
      // Ranking is a help, not a need: the suppliers can still be picked. As on
      // the web, only a new RFQ says that it failed.
      if (!_isEditing) {
        CustomToast.showToast(
          erpErrorText(e, 'Could not check what the suppliers can deliver'),
          type: ToastType.warning,
        );
      }
      setState(() => _matching = false);
      await _options.suppliers.load();
    }
  }

  void _onSearch(String query) {
    if (_ranked == null) {
      _options.suppliers.search(query);
    } else {
      setState(() => _query = query.trim().toLowerCase());
    }
  }

  List<RfqVendor> get _shown {
    final ranked = _ranked;
    if (ranked == null) return _options.suppliers.items;
    return [
      for (final vendor in ranked)
        if ((!_onlyCapable || vendor.canDeliver) &&
            (_query.isEmpty ||
                vendor.label.toLowerCase().contains(_query) ||
                vendor.matchedItems.any(
                  (item) => item.toLowerCase().contains(_query),
                )))
          vendor,
    ];
  }

  Widget _option(BuildContext context, RfqVendor vendor, bool selected) {
    final theme = Theme.of(context);
    final matched = vendor.matched;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(vendor.label, style: theme.textTheme.bodySmall),
            ),
            if (matched != null && vendor.total > 0)
              GenericChip(
                label: vendor.canDeliver
                    ? 'Covers $matched/${vendor.total}'
                    : 'No match',
                color: !vendor.canDeliver
                    ? Colors.blueGrey
                    : (matched >= vendor.total ? Colors.teal : Colors.orange),
              ),
          ],
        ),
        if (vendor.matchedItems.isNotEmpty)
          Text(
            vendor.matchedItems.join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final theme = Theme.of(context);
      final ranked = _ranked;
      final suppliers = _options.suppliers;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          MultiSelectSearchableDropdown<RfqVendor>(
            label: 'Suppliers',
            isRequired: true,
            hint: 'Select suppliers',
            searchHint: ranked == null
                ? 'Search by name'
                : 'Search by name or item',
            options: _shown,
            selectedItems: widget.selected,
            idOf: (v) => v.id,
            chipLabel: (v) => v.label,
            searchController: _search,
            isLoading: _matching,
            hasMore: ranked == null && suppliers.hasMore,
            isLoadingMore: ranked == null && suppliers.isLoadingMore,
            onLoadMore: suppliers.loadMore,
            onChanged: widget.onChanged,
            optionBuilder: _option,
          ),
          if (ranked != null) ...[
            Text(
              '${ranked.where((v) => v.canDeliver).length} of '
              '${ranked.length} suppliers can deliver some of these items. '
              'Best matches come first.',
              style: theme.textTheme.labelLarge,
            ),
            if (!_isEditing)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  'Only suppliers who can deliver these items',
                  style: theme.textTheme.bodySmall,
                ),
                value: _onlyCapable,
                onChanged: (v) => setState(() => _onlyCapable = v),
              ),
          ],
        ],
      );
    },
  );
}
