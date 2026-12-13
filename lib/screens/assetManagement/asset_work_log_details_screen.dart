import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_work_log_models.dart';
import '../../providers/assetManagementProviders/asset_work_log_provider.dart';
import '../../repositories/assetManagementRepositories/asset_work_log_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../widgets/cards/info_card.dart';
import 'modals/asset_work_log_modals.dart';
import 'utils/asset_log_details_view.dart';
import 'utils/asset_record_page.dart';
import 'utils/asset_setup_widgets.dart';

/// One work log. [companyId], when the page was opened from a list, lets the
/// edit offer the asset's meter readings and fuel logs.
class AssetWorkLogDetailsScreen extends StatelessWidget {
  final String id;
  final String? companyId;

  const AssetWorkLogDetailsScreen({
    super.key,
    required this.id,
    this.companyId,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetWorkLogDetailsProvider(
      repository: context.read<AssetWorkLogRepository>(),
      id: id,
    ),
    child: AssetLogDetailsView<AssetWorkLogDetailsProvider, WorkLogRecord>(
      fallbackTitle: 'Work Log',
      noun: 'work log',
      title: (record) => record.assetName,
      subtitle: (record) => record.assetCode,
      historyEndpoint: (record) =>
          ApiEndpoints.assetWorkLogHistoryById(record.id),
      deletePrompt: (record) =>
          'Delete the work log of ${record.assetName} on ${assetDate(record.workDate)}?',
      onEdit: (context, provider, record) => showAssetSheet<void>(
        context,
        AssetWorkLogFormModal(
          repository: provider.repository,
          companyId: companyId ?? '',
          record: record,
          onSave: provider.update,
        ),
      ),
      cards: _cards,
    ),
  );

  static String _clock(String? time) =>
      time == null ? '—' : (time.length >= 5 ? time.substring(0, 5) : time);

  List<Widget> _cards(WorkLogRecord record) => [
    InfoCardDetailed(
      margin: assetCardMargin,
      icon: Icons.construction_rounded,
      color: AppTheme.secondaryColor,
      title: 'Work Overview',
      rows: [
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
          icon: Icons.event_outlined,
          label: 'Work Date',
          value: assetDate(record.workDate),
        ),
        InfoRow(
          icon: Icons.schedule_rounded,
          label: 'Time',
          value: '${_clock(record.startTime)} – ${_clock(record.endTime)}',
        ),
        InfoRow(
          icon: Icons.timer_outlined,
          label: 'Run Hours',
          value: assetQuantity(record.runHours),
        ),
      ],
    ),
    InfoCardDetailed(
      margin: assetCardMargin,
      icon: Icons.speed_rounded,
      color: Colors.indigo,
      title: 'Meter and Fuel',
      rows: [
        InfoRow(
          icon: Icons.play_arrow_rounded,
          label: 'Start Meter',
          value: assetQuantity(record.startMeter),
        ),
        InfoRow(
          icon: Icons.stop_rounded,
          label: 'End Meter',
          value: assetQuantity(record.endMeter),
        ),
        InfoRow(
          icon: Icons.speed_rounded,
          label: 'Meter Reading',
          value: record.meterReadingId == null
              ? '—'
              : '#${record.meterReadingId}',
        ),
        InfoRow(
          icon: Icons.local_gas_station_rounded,
          label: 'Fuel Log',
          value: record.fuelLogId == null ? '—' : '#${record.fuelLogId}',
        ),
      ],
    ),
    InfoCardDetailed(
      margin: assetCardMargin,
      icon: Icons.work_outline_rounded,
      color: Colors.teal,
      title: 'Booked To',
      rows: [
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Project',
          value: assetOrDash(record.projectName),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Cost Center',
          value: assetOrDash(record.costCenterName),
        ),
        InfoRow(
          icon: Icons.person_outline_rounded,
          label: 'Operator',
          value: assetOrDash(record.operatorName),
        ),
      ],
    ),
    AssetTextCard(
      title: 'Work Description',
      icon: Icons.notes_rounded,
      text: record.description,
    ),
    AssetTextCard(
      title: 'Remarks',
      icon: Icons.comment_outlined,
      text: record.remarks,
    ),
  ];
}
