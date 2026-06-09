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

  static Color requisitionStatusColor(String status) {
    return switch (status.toUpperCase()) {
      'DRAFT' => Colors.grey.shade600,
      'SUBMITTED' => AppTheme.primaryColor,
      'REJECTED' => AppTheme.dangerColor,
      'APPROVED' => Colors.green,
      'RECIEVED' => Colors.teal,
      _ => Colors.grey,
    };
  }

  static Color requisitionPriorityColor(String priority) {
    return switch (priority.toUpperCase()) {
      'LOW' => Colors.grey.shade600,
      'MEDIUM' => Colors.teal,
      'HIGH' => Colors.orange,
      'URGENT' => AppTheme.dangerColor,
      _ => Colors.grey,
    };
  }
}