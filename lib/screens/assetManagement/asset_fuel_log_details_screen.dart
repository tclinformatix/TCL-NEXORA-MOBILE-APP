import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_fuel_log_models.dart';
import '../../providers/assetManagementProviders/asset_fuel_log_provider.dart';
import '../../repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../widgets/cards/info_card.dart';
import 'modals/asset_fuel_log_modals.dart';
import 'utils/asset_log_details_view.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';

/// One fuel log.
class AssetFuelLogDetailsScreen extends StatelessWidget {
  final String id;

  const AssetFuelLogDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetFuelLogDetailsProvider(
      repository: context.read<AssetFuelLogRepository>(),
      id: id,
    ),
    child: AssetLogDetailsView<AssetFuelLogDetailsProvider, FuelLogRecord>(
      fallbackTitle: 'Fuel Log',
      noun: 'fuel log',
      title: (record) => record.assetName,
      subtitle: (record) => record.assetCode,
      historyEndpoint: (record) =>
          ApiEndpoints.assetFuelLogHistoryById(record.id),
      deletePrompt: (record) =>
          'Delete the fuel log of ${record.assetName}'
          '${record.slipNo.isEmpty ? '' : ' (slip ${record.slipNo})'}?',
      onEdit: (context, provider, record) => showErpSheet<void>(
        context,
        AssetFuelLogFormModal(
          repository: provider.repository,
          companyId: '',
          fuelTypes: const {},
          fuelUnits: const {},
          record: record,
          onSave: provider.update,
        ),
      ),
      cards: _cards,
    ),
  );

  List<Widget> _cards(FuelLogRecord record) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.local_gas_station_rounded,
      color: AppTheme.secondaryColor,
      title: 'Fuel Overview',
      rows: [
        InfoRow(
          icon: Icons.inventory_2_outlined,
          label: 'Asset',
          value: erpOrDash(record.assetName),
        ),
        InfoRow(
          icon: Icons.qr_code_rounded,
          label: 'Code',
          value: erpOrDash(record.assetCode),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Fuel Date',
          value: erpDate(record.fuelDate),
        ),
        InfoRow(
          icon: Icons.opacity_rounded,
          label: 'Fuel Type',
          value: erpChoiceLabel(assetFuelTypeNames, record.fuelType),
        ),
        InfoRow(
          icon: Icons.receipt_long_outlined,
          label: 'Slip No',
          value: erpOrDash(record.slipNo),
        ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.payments_outlined,
      color: Colors.indigo,
      title: 'Cost',
      rows: [
        InfoRow(
          icon: Icons.scale_outlined,
          label: 'Quantity',
          value:
              '${erpQuantity(record.quantity)} ${erpChoiceLabel(assetFuelUnitNames, record.unit)}',
        ),
        InfoRow(
          icon: Icons.sell_outlined,
          label: 'Rate Per Unit',
          value: erpQuantity(record.rate),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Total Cost',
          value: erpQuantity(record.totalCost),
        ),
        InfoRow(
          icon: Icons.storefront_outlined,
          label: 'Supplier',
          value: erpOrDash(record.supplierName),
        ),
      ],
    ),
    ErpTextCard(title: 'Notes', icon: Icons.notes_rounded, text: record.notes),
  ];
}
