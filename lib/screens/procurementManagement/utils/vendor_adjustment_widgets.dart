import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../../theme/app_theme.dart';

/// The colour of a vendor adjustment's status key.
Color vendorAdjustmentStatusColor(String status) => switch (status) {
  VendorAdjustmentStatus.draft => Colors.blueGrey,
  VendorAdjustmentStatus.submitted => Colors.orange,
  VendorAdjustmentStatus.approved => Colors.blue,
  VendorAdjustmentStatus.posted => Colors.green,
  VendorAdjustmentStatus.reversed => Colors.brown,
  VendorAdjustmentStatus.rejected => AppTheme.dangerColor,
  VendorAdjustmentStatus.cancelled => Colors.blueGrey,
  _ => Colors.blueGrey,
};

/// The words of a key, else the key.
String vendorAdjustmentLabel(String label, String key) =>
    label.isEmpty ? key : label;
