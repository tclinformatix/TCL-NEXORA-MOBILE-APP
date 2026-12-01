import 'package:material_ui/material_ui.dart';

/// The tabs of the Employee Workspace, in order.
enum WorkspaceTab {
  overview('Overview', Icons.space_dashboard_rounded),
  attendance('Attendance', Icons.fingerprint_rounded),
  pay('Pay', Icons.account_balance_wallet_rounded),
  leave('Leave', Icons.luggage_rounded),
  team('Team', Icons.account_tree_rounded);

  final String label;
  final IconData icon;

  const WorkspaceTab(this.label, this.icon);
}
