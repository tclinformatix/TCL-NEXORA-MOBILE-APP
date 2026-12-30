import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/uom_conversion_list_provider.dart';
import '../../providers/inventoryManagementProviders/uom_conversion_options.dart';
import '../../repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/uom_conversion_modals.dart';

/// Opens a conversion's own page.
Future<Object?> openUomConversion(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.uomConversionDetails, arguments: id);

/// The chip of a rule's active flag.
CardStatus uomConversionStatus(bool isActive) => isActive
    ? (label: 'Active', color: Colors.green)
    : (label: 'Inactive', color: Colors.blueGrey);

/// A company's rules for converting between units of measurement.
class UomConversionScreen extends StatelessWidget {
  const UomConversionScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        UomConversionListProvider(context.read<UomConversionRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final UomConversionListProvider _provider = context
      .read<UomConversionListProvider>();

  late final _fromSearch = DebouncedSearchController(
    (q) => _provider.options.from.search(q),
  );
  late final _toSearch = DebouncedSearchController(
    (q) => _provider.options.to.search(q),
  );

  /// The units the filters are set to, kept for when a search has moved them
  /// off the loaded page.
  UomOption? _from;
  UomOption? _to;

  @override
  void dispose() {
    _fromSearch.dispose();
    _toSearch.dispose();
    super.dispose();
  }

  /// [unit] while the filter is still set to it.
  UomOption? _chosen(UomOption? unit, String key) =>
      unit != null && unit.id == _provider.filter(key) ? unit : null;

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openUomConversion(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    UomConversion? created;
    await showErpSheet<void>(
      context,
      UomConversionFormModal(
        choices: _provider.conversionChoices,
        options: UomConversionOptions(
          _provider.repository,
          companyId: _provider.companyId,
        ),
        initialFrom: _chosen(_from, UomConversionListProvider.fromFilter),
        initialTo: _chosen(_to, UomConversionListProvider.toFilter),
        onSave: (draft, from, to) async {
          created = await _provider.create(
            fromId: from!.id,
            toId: to!.id,
            draft: draft,
          );
          return created != null;
        },
      ),
    );
    // As on the web, the new rule opens.
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _open(id);
  }

  Future<void> _delete(UomConversion row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete UOM Conversion',
      subtitle:
          'Are you sure you want to delete the conversion from '
          '"${row.fromName}" to "${row.toName}"?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(UomConversion row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.uomConversionHistoryById(row.id),
    title: 'UOM Conversion History',
    name: '${row.fromName} to ${row.toName}',
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<UomConversion, UomConversionListProvider>(
        route: AppRoutes.uomConversion,
        title: 'UOM Conversion',
        // The server has no text search for conversions.
        searchHint: null,
        emptyIcon: Icons.swap_horiz_rounded,
        emptyText: 'No UOM Conversions Found.',
        filteredEmptyText: 'No conversions match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.uomConversion,
          PermissionAction.view,
        ),
        pickers: {'from': _fromSearch, 'to': _toSearch},
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.uomConversionHistory,
                model: 'UoM Conversion',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Conversion',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(UomConversionListProvider provider, double width) => [
    ErpPickerField(
      picker: provider.options.from,
      search: _fromSearch,
      label: 'From UOM',
      hint: 'All From UOMs',
      icon: Icons.straighten_rounded,
      isDense: true,
      width: width,
      selectedId: provider.filter(UomConversionListProvider.fromFilter),
      known: _from,
      onChanged: (id) {
        _from = provider.options.from.byId(id);
        provider.setFilter(UomConversionListProvider.fromFilter, id);
      },
    ),
    ErpPickerField(
      picker: provider.options.to,
      search: _toSearch,
      label: 'To UOM',
      hint: 'All To UOMs',
      icon: Icons.straighten_rounded,
      isDense: true,
      width: width,
      selectedId: provider.filter(UomConversionListProvider.toFilter),
      known: _to,
      onChanged: (id) {
        _to = provider.options.to.byId(id);
        provider.setFilter(UomConversionListProvider.toFilter, id);
      },
    ),
  ];

  Widget _card(UomConversionListProvider provider, UomConversion row) =>
      ErpCard(
        tag: row.typeLabel,
        title: '${row.fromLabel} → ${row.toLabel}',
        status: uomConversionStatus(row.isActive),
        details: row.isFormula
            ? [
                CardDetail('Formula', row.formula, maxLines: 2),
                CardDetail(
                  'Inverse',
                  row.inverseFormula.isEmpty ? '—' : row.inverseFormula,
                  maxLines: 2,
                ),
              ]
            : [CardDetail('Factor', uomFactorText(row.factor))],
        onTap: () => _open(row.id),
        actions: [
          if (provider.canViewHistory)
            (
              icon: Icons.history_rounded,
              label: 'View History',
              onTap: () => _history(row),
            ),
          if (provider.canDelete)
            (
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              onTap: () => _delete(row),
            ),
        ],
      );
}
