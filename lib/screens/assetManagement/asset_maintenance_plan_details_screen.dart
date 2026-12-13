import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_maintenance_plan_models.dart';
import '../../providers/assetManagementProviders/asset_maintenance_plan_provider.dart';
import '../../repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../widgets/cards/info_card.dart';
import 'modals/asset_maintenance_plan_modals.dart';
import 'utils/asset_log_details_view.dart';
import 'utils/asset_record_page.dart';
import 'utils/asset_setup_widgets.dart';

/// The colour of a plan's status key.
Color assetMaintenanceStatusColor(String status) => switch (status) {
  'ON_TRACK' => Colors.teal,
  'DUE' => Colors.orange,
  'OVERDUE' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// One maintenance plan.
class AssetMaintenancePlanDetailsScreen extends StatelessWidget {
  final String id;

  const AssetMaintenancePlanDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetMaintenancePlanDetailsProvider(
      repository: context.read<AssetMaintenancePlanRepository>(),
      id: id,
    ),
    child:
        AssetLogDetailsView<
          AssetMaintenancePlanDetailsProvider,
          MaintenancePlanRecord
        >(
          fallbackTitle: 'Maintenance Plan',
          noun: 'maintenance plan',
          title: (record) => record.name,
          subtitle: (record) => '${record.assetName} (${record.assetCode})',
          historyEndpoint: (record) =>
              ApiEndpoints.assetMaintenancePlanHistoryById(record.id),
          deletePrompt: (record) =>
              'Delete the plan "${record.name}" of ${record.assetName}?',
          onEdit: (context, provider, record) => showAssetSheet<void>(
            context,
            AssetMaintenancePlanFormModal(
              repository: provider.repository,
              companyId: '',
              record: record,
              onSave: provider.update,
            ),
          ),
          cards: _cards,
        ),
  );

  List<Widget> _cards(MaintenancePlanRecord record) => [
    InfoCardDetailed(
      margin: assetCardMargin,
      icon: Icons.build_circle_outlined,
      color: AppTheme.secondaryColor,
      title: 'Plan Overview',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: assetChipValue(
            assetChoiceLabel(assetMaintenanceStatusNames, record.statusKey),
            assetMaintenanceStatusColor(record.statusKey),
          ),
        ),
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Plan',
          value: record.active ? 'Active' : 'Inactive',
        ),
        InfoRow(
          icon: Icons.inventory_2_outlined,
          label: 'Asset',
          value: assetOrDash(record.assetName),
        ),
        InfoRow(
          icon: Icons.qr_code_rounded,
          label: 'Code',
          value: assetOrDash(record.assetCode),
        ),
        InfoRow(
          icon: Icons.repeat_rounded,
          label: 'Interval',
          value: record.isByDays
              ? assetCount(record.intervalDays!, 'day')
              : '${assetQuantity(record.intervalHours)} hrs',
        ),
      ],
    ),
    InfoCardDetailed(
      margin: assetCardMargin,
      icon: Icons.event_available_outlined,
      color: Colors.indigo,
      title: 'Servicing',
      rows: [
        InfoRow(
          icon: Icons.history_toggle_off_rounded,
          label: 'Last Service',
          value: assetDate(record.lastServiceDate),
        ),
        InfoRow(
          icon: Icons.speed_rounded,
          label: 'Last Service Hours',
          value: record.lastServiceHours == null
              ? '—'
              : '${assetQuantity(record.lastServiceHours)} hrs',
        ),
        InfoRow(
          icon: Icons.event_rounded,
          label: 'Next Due',
          value: assetDate(record.nextDueDate),
        ),
        InfoRow(
          icon: Icons.timer_outlined,
          label: 'Next Due Hours',
          value: record.nextDueHours == null
              ? '—'
              : '${assetQuantity(record.nextDueHours)} hrs',
        ),
      ],
    ),
  ];
}
