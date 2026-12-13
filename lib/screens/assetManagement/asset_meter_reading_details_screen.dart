import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_meter_reading_models.dart';
import '../../providers/assetManagementProviders/asset_meter_reading_provider.dart';
import '../../repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../widgets/cards/info_card.dart';
import 'modals/asset_meter_reading_modals.dart';
import 'utils/asset_log_details_view.dart';
import 'utils/asset_record_page.dart';
import 'utils/asset_setup_widgets.dart';

/// One meter reading.
class AssetMeterReadingDetailsScreen extends StatelessWidget {
  final String id;

  const AssetMeterReadingDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetMeterReadingDetailsProvider(
      repository: context.read<AssetMeterReadingRepository>(),
      id: id,
    ),
    child:
        AssetLogDetailsView<
          AssetMeterReadingDetailsProvider,
          MeterReadingRecord
        >(
          fallbackTitle: 'Meter Reading',
          noun: 'meter reading',
          title: (record) => record.assetName,
          subtitle: (record) => record.assetCode,
          historyEndpoint: (record) =>
              ApiEndpoints.assetMeterReadingHistoryById(record.id),
          deletePrompt: (record) =>
              'Delete the reading of ${record.assetName}?',
          onEdit: (context, provider, record) => showAssetSheet<void>(
            context,
            AssetMeterReadingFormModal(
              repository: provider.repository,
              companyId: '',
              meterTypes: assetMeterTypeNames,
              record: record,
              onSave: provider.update,
            ),
          ),
          cards: _cards,
        ),
  );

  List<Widget> _cards(MeterReadingRecord record) => [
    InfoCardDetailed(
      margin: assetCardMargin,
      icon: Icons.speed_rounded,
      color: AppTheme.secondaryColor,
      title: 'Reading Overview',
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
          icon: Icons.speed_rounded,
          label: 'Meter Type',
          value: assetChoiceLabel(assetMeterTypeNames, record.meterType),
        ),
        InfoRow(
          icon: Icons.pin_outlined,
          label: 'Reading Value',
          value: assetQuantity(record.value),
        ),
        InfoRow(
          icon: Icons.schedule_rounded,
          label: 'Read At',
          value: assetDateTime(record.readingAt),
        ),
      ],
    ),
    AssetTextCard(
      title: 'Source Note',
      icon: Icons.notes_rounded,
      text: record.sourceNote,
    ),
  ];
}
