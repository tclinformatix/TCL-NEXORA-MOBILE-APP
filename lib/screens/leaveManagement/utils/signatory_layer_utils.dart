import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/signatory_layer_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../utils/date_formats.dart';

/// Shown wherever a layer has no department, i.e. it applies to every
/// department at its location.
const String allDepartmentsLabel = 'All Departments';

String departmentLabel(SignatoryLayerDepartmentModel? department) =>
    department?.name ?? allDepartmentsLabel;

String formatLayerDate(DateTime? date, {bool withTime = false}) {
  if (date == null) return 'N/A';
  final pattern = withTime ? 'dd MMM yyyy, hh:mm a' : 'dd MMM yyyy';
  return dateFormat(pattern).format(date.toLocal());
}

/// `Layer 1`.
class SignatoryLayerBadge extends StatelessWidget {
  final int layer;

  const SignatoryLayerBadge({super.key, required this.layer});

  @override
  Widget build(BuildContext context) {
    return OutlinedChip(
      label: 'Layer $layer',
      color: AppTheme.primaryColor,
      labelStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}

/// Read-only row for one assigned signatory — shared by the "all signatories"
/// sheet and the details screen.
class SignatoryLayerSignatoryTile extends StatelessWidget {
  final int index;
  final SignatoryLayerSignatoryModel signatory;

  const SignatoryLayerSignatoryTile({
    super.key,
    required this.index,
    required this.signatory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = [
      signatory.designation,
      signatory.department,
      signatory.workingLocation,
    ].where((part) => part.trim().isNotEmpty).join(' • ');
    final status = signatory.status;
    final isActive = status?.toLowerCase() == 'active';
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.blueGrey.withAlpha(40),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: AppTheme.primaryColor.withAlpha(30),
              foregroundColor: AppTheme.primaryColor,
              child: Text('$index', style: theme.textTheme.labelLarge),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    signatory.name.isEmpty
                        ? signatory.employeeId
                        : signatory.name,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      GenericChip(
                        label: 'ID: ${signatory.employeeId}',
                        color: Colors.blueGrey,
                      ),
                      if (status != null && status.isNotEmpty)
                        GenericChip(
                          label: status,
                          color: isActive ? Colors.green : Colors.grey,
                        ),
                    ],
                  ),
                  if (meta.isNotEmpty)
                    Text(meta, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
