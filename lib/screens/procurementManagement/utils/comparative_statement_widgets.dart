import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/comparative_statement_models.dart';
import '../../../theme/app_theme.dart';

/// The colour of a comparative statement's status key.
Color comparisonStatusColor(String status) => switch (status) {
  ComparisonStatus.draft => Colors.blueGrey,
  ComparisonStatus.pendingApproval => Colors.orange,
  ComparisonStatus.approved => Colors.teal,
  ComparisonStatus.rejected => AppTheme.dangerColor,
  ComparisonStatus.cancelled => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};
