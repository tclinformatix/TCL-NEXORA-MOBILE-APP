import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/raised_requisition_models.dart';
import '../../../theme/app_theme.dart';

/// The colour of a raise's status key.
Color raisedStatusColor(String status) => switch (status) {
  RaisedStatus.pending => Colors.orange,
  RaisedStatus.rfq => Colors.blue,
  RaisedStatus.poCreated => Colors.indigo,
  RaisedStatus.poApproved => Colors.teal,
  RaisedStatus.cancelled => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};
