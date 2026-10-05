import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'color_utils.dart';

class ColorResolver {
  static Color attendanceRegularizationStatusColor(String status) {
    return switch (status.toLowerCase()) {
      'pending' => Colors.orange,
      'approved' => Colors.green,
      'rejected' => AppTheme.dangerColor,
      _ => Colors.grey,
    };
  }

  static Color attendanceStatusColor(String status) {
    return switch (status.toLowerCase()) {
      'present' => Colors.green,
      'absent' => AppTheme.dangerColor,
      'late' => Colors.amber,
      'half_day' => Colors.cyan,
      'on_leave' => Colors.teal,
      'exchanged_leave' => Colors.deepOrange,
      'holiday' => Colors.blue,
      _ => Colors.grey,
    };
  }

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
      'LOW' => Colors.teal,
      'MEDIUM' => Colors.orange,
      'HIGH' => AppTheme.dangerColor,
      'URGENT' => Colors.black,
      _ => Colors.grey,
    };
  }

  static Color requisitionStatsColor(String key) {
    return switch (key) {
      'total-requisitions' => AppTheme.primaryColor.toMaterialColor,
      'po-fulfillment' => AppTheme.secondaryColor.toMaterialColor,
      'total-value' => Colors.green,
      'overdue-deliveries' => AppTheme.dangerColor.toMaterialColor,
      'priority-scale' => Colors.orange,
      _ => Colors.grey
    };
  }
}