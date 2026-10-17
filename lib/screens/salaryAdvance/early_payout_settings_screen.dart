import 'package:material_ui/material_ui.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../routes/app_routes.dart';
import '../applicationTemplates/module_settings_screen.dart';

/// Early Payout Settings (payroll payment collection) — the company's document
/// rules and application templates. See [ModuleSettingsScreen].
class EarlyPayoutSettingsScreen extends StatelessWidget {
  const EarlyPayoutSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleSettingsScreen(
      module: ApplicationTemplateModuleConfig.earlyPayout,
      currentRoute: AppRoutes.earlyPayoutSettings,
    );
  }
}
