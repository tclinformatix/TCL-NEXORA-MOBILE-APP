import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ColorResolver {
  static Color assetStatusColor(String status) {
    return switch (status.toLowerCase()) {
      'draft' => AppTheme.secondaryColor,
      'idle' => Colors.grey.shade800,
      'active' => Colors.green,
      'assigned' => AppTheme.primaryColor,
      'sold' => Colors.teal,
      'under maintenance' => Colors.orange,
      'breakdown' => AppTheme.dangerColor,
      'lost' => AppTheme.dangerColor,
      _ => Colors.grey,
    };
  }
}