import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/uom_conversion_details_provider.dart';
import '../../repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/uom_conversion_modals.dart';
import 'uom_conversion_screen.dart' show uomConversionStatus;

/// One conversion rule between two units of measurement.
class UomConversionDetailsScreen extends StatelessWidget {
  final String id;

  const UomConversionDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => UomConversionDetailsProvider(
      repository: context.read<UomConversionRepository>(),
      id: id,
    ),
    child: const _DetailsPage(),
  );
}

class _DetailsPage extends StatefulWidget {
  const _DetailsPage();

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage> {
  late final UomConversionDetailsProvider _provider = context
      .read<UomConversionDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _edit(UomConversion record) => showErpSheet<void>(
    context,
    UomConversionFormModal(
      record: record,
      choices: _provider.choices,
      onSave: (draft, _, _) => _provider.update(draft),
    ),
  );

  Future<void> _delete(UomConversion record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete UOM Conversion',
      subtitle:
          'Are you sure you want to delete the conversion from '
          '"${record.fromName}" to "${record.toName}"?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete()) _back();
  }

  void _history(UomConversion record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.uomConversionHistoryById(record.id),
    title: 'UOM Conversion History',
    name: '${record.fromName} to ${record.toName}',
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UomConversionDetailsProvider>();
    final record = provider.record;

    return ErpRecordPage(
      fallbackTitle: 'UOM Conversion',
      title: record == null ? null : '${record.fromShort} → ${record.toShort}',
      subtitle: record?.companyName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.uomConversion,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      fab: record == null ? null : _fab(provider, record),
      cards: record == null ? const [] : _cards(record),
    );
  }

  Widget? _fab(UomConversionDetailsProvider provider, UomConversion record) =>
      erpFab([
        if (provider.canViewHistory)
          ActionButton(
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'Audit History',
            onPressed: () => _history(record),
          ),
        if (provider.canEdit)
          ActionButton(
            icon: Icons.edit_outlined,
            color: AppTheme.primaryColor,
            tooltip: 'Edit Conversion',
            onPressed: () => _edit(record),
          ),
        if (provider.canDelete)
          ActionButton(
            icon: Icons.delete_outline_rounded,
            color: AppTheme.dangerColor,
            tooltip: 'Delete Conversion',
            onPressed: () => _delete(record),
          ),
      ]);

  List<Widget> _cards(UomConversion record) {
    final status = uomConversionStatus(record.isActive);
    return [
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.swap_horiz_rounded,
        color: AppTheme.secondaryColor,
        title: 'Conversion Specifications',
        rows: [
          InfoRow(
            icon: Icons.north_east_rounded,
            label: 'From UOM',
            value: erpOrDash(record.fromLabel),
          ),
          InfoRow(
            icon: Icons.south_west_rounded,
            label: 'To UOM',
            value: erpOrDash(record.toLabel),
          ),
          InfoRow(
            icon: Icons.business_outlined,
            label: 'Company',
            value: erpOrDash(record.companyName),
          ),
          InfoRow(
            icon: Icons.category_outlined,
            label: 'Conversion Type',
            value: erpOrDash(record.typeLabel),
          ),
          InfoRow(
            icon: Icons.toggle_on_outlined,
            label: 'Status',
            valueWidget: erpChipValue(status.label, status.color),
          ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.functions_rounded,
        color: Colors.teal,
        title: record.isFormula ? 'Formulas' : 'Factor',
        rows: record.isFormula
            ? [
                InfoRow(
                  icon: Icons.arrow_forward_rounded,
                  label: 'Formula',
                  value: erpOrDash(record.formula),
                ),
                InfoRow(
                  icon: Icons.arrow_back_rounded,
                  label: 'Inverse Formula',
                  value: erpOrDash(record.inverseFormula),
                ),
              ]
            : [
                InfoRow(
                  icon: Icons.close_rounded,
                  label: 'Factor',
                  value: erpOrDash(uomFactorText(record.factor)),
                ),
                InfoRow(
                  icon: Icons.drag_handle_rounded,
                  label: 'Meaning',
                  value:
                      '1 ${record.fromShort} = '
                      '${uomFactorText(record.factor)} ${record.toShort}',
                ),
              ],
      ),
    ];
  }
}
