import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/supplier_quotation_models.dart';
import '../../../theme/app_theme.dart';

/// The colour of a quotation's status key.
Color quotationStatusColor(String status) => switch (status) {
  QuotationStatus.pending => Colors.orange,
  QuotationStatus.viewed => Colors.blue,
  QuotationStatus.submitted => Colors.teal,
  QuotationStatus.cancelled => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};
