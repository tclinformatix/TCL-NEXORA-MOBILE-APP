import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/rfq_models.dart';
import '../../../theme/app_theme.dart';

/// The colour of an RFQ's status key.
Color rfqStatusColor(String status) => switch (status) {
  RfqStatus.draft => Colors.orange,
  RfqStatus.published => Colors.teal,
  RfqStatus.cancelled => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};
