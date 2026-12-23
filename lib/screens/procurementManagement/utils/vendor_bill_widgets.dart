import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/vendor_bill_models.dart';
import '../../../theme/app_theme.dart';

/// The colour of a vendor bill's status key.
Color vendorBillStatusColor(String status) => switch (status) {
  VendorBillStatus.draft => Colors.blueGrey,
  VendorBillStatus.pendingApproval => Colors.orange,
  VendorBillStatus.posted => Colors.green,
  VendorBillStatus.rejected => AppTheme.dangerColor,
  VendorBillStatus.reversed => Colors.brown,
  _ => Colors.blueGrey,
};

/// The colour of a three-way match result.
Color vendorBillMatchColor(String status) => switch (status) {
  VendorBillMatch.matched => Colors.green,
  VendorBillMatch.variance => Colors.orange,
  VendorBillMatch.exception => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The words of a key, else the key.
String vendorBillLabel(String label, String key) => label.isEmpty ? key : label;
