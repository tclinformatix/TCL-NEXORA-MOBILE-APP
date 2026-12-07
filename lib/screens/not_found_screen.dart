import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';

import '../routes/app_navigation.dart';
import '../routes/app_routes.dart';
import 'app_shell.dart';

class NotFoundScreen extends StatelessWidget {
  final String currentRoute;
  final String title;

  const NotFoundScreen({
    super.key,
    required this.currentRoute,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return AppShell(
      currentRoute: currentRoute,
      child: CustomScrollView(
        slivers: [
          CustomSliverAppBar(title: title, pinned: true,),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "404",
                      style: Theme.of(context).textTheme.displayLarge?.apply(
                        fontSizeFactor: 2,
                        fontWeightDelta: 2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      "NOT FOUND",
                      style: Theme.of(context).textTheme.displayMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "We couldn't find the page you were looking for. The "
                      'link might be broken, or the resource may have been '
                      'permanently deleted from our system.',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            shape: Theme.of(context).elevatedButtonTheme.style
                                ?.shape?.resolve(WidgetState.values.toSet())
                          ),
                          onPressed: () {
                            // With no earlier page, Home is the way out.
                            if (!AppNavigation.goBack()) {
                              AppNavigation.replaceCurrent(AppRoutes.home);
                            }
                          },
                          icon: const Icon(Icons.arrow_back_ios_new_rounded),
                          label: const Text('Go Back'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            // This screen is a history entry itself; swap it for
                            // the dashboard so back doesn't return here.
                            AppNavigation.replaceCurrent(AppRoutes.home);
                          },
                          icon: const Icon(Icons.home),
                          label: const Text('Back to Home'),
                        ),
                      ],
                    ),

                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
