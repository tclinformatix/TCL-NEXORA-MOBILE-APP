import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';

import '../../routes/app_routes.dart';
import '../app_shell.dart';

class DashboardAnalyticsScreen extends StatelessWidget {
  const DashboardAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      currentRoute: AppRoutes.dashboardsAnalytics,
      child: CustomScrollView(
        slivers: [
          const CustomSliverAppBar(title: 'Employee Workspace'),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dashboard Analytics',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Placeholder Dashboard Analytics screen.\nTODO: Add KPIs/charts here to match the web ERP analytics dashboard.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'Coming soon',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]
      ),
    );
  }
}
