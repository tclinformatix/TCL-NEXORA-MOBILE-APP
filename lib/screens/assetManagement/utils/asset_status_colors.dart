import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';

/// The colour of an asset's status.
Color assetStatusColor(String status) => switch (status) {
  'ACTIVE' => Colors.teal,
  'ASSIGNED' => Colors.indigo,
  'IDLE' => Colors.orange,
  'UNDER_MAINTENANCE' => Colors.deepOrange,
  'BREAKDOWN' || 'LOST' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The colour of an asset request's status key.
Color assetRequestStatusColor(String status) => switch (status) {
  'SUBMITTED' => Colors.blue,
  'APPROVED' => Colors.teal,
  'REJECTED' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The colour of a return request's status key.
Color assetReturnStatusColor(String status) => switch (status) {
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.teal,
  'REJECTED' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

/// The colour of an allocation, by its name, such as "Waiting for Stock".
Color assetAllocationColor(String allocation) =>
    switch (allocation.toLowerCase()) {
      'assigned' => Colors.indigo,
      'waiting for stock' => Colors.orange,
      _ => Colors.blueGrey,
    };
