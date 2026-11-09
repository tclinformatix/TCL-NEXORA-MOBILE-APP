import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../providers/payrollProviders/tax_management_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/payroll_settings_utils.dart';

/// Tax Management (`tax-management`): the hub for the three tax lists. The
/// web shows them as tabs; here each is a tile that opens its own list screen,
/// offered only when the user holds that list's own `view` permission.
class TaxManagementScreen extends StatefulWidget {
  const TaxManagementScreen({super.key});

  @override
  State<TaxManagementScreen> createState() => _TaxManagementScreenState();
}

class _TaxManagementScreenState extends State<TaxManagementScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<TaxManagementProvider>();
      provider.resetState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
    });
  }

  Future<void> _refresh() {
    return context.read<TaxManagementProvider>().checkActionPermissions(
      context: context,
      forceRefresh: true,
    );
  }

  void _open(String route) {
    AppRoutes.navigatorKey.currentState?.pushNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaxManagementProvider>();

    return AppShell(
      currentRoute: AppRoutes.taxManagement,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            const CustomSliverAppBar(
              floating: true,
              pinned: true,
              title: 'Tax Management',
            ),

            if (provider.permissionStatus == DataUiStatus.initial ||
                provider.permissionStatus == DataUiStatus.loading) ...[
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 72),
              ),
            ] else if (!provider.hasViewPermission) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.taxManagement,
                    PermissionAction.view,
                  ),
                ),
              ),
            ] else if (!provider.hasAnyList) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.lock_outline_rounded, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          'Nothing to Open',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You can open Tax Management, but none of its '
                          'lists (Tax Summary, Tax Brackets, Manual Tax) have '
                          'been shared with you.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ] else ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                sliver: SliverList.list(
                  children: [
                    if (provider.canViewSummary) ...[
                      PayrollSettingsNavTile(
                        icon: Icons.pie_chart_outline_rounded,
                        color: AppTheme.primaryColor,
                        title: 'Tax Summary',
                        subtitle:
                            'Tax taken from each payroll run, and who paid it',
                        onTap: () => _open(AppRoutes.taxSummary),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (provider.canViewBrackets) ...[
                      PayrollSettingsNavTile(
                        icon: Icons.stacked_bar_chart_rounded,
                        color: Colors.teal,
                        title: 'Tax Brackets',
                        subtitle: 'The rate for each slice of income',
                        onTap: () => _open(AppRoutes.taxBrackets),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (provider.canViewManualTax)
                      PayrollSettingsNavTile(
                        icon: Icons.payments_outlined,
                        color: Colors.indigo,
                        title: 'Manual Tax',
                        subtitle: 'A fixed tax amount set for an employee',
                        onTap: () => _open(AppRoutes.manualTax),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
