import 'package:material_ui/material_ui.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../routes/app_routes.dart';
import '../applicationTemplates/module_settings_screen.dart';

/// Salary Advance Settings — the company's document rules and application
/// templates. See [ModuleSettingsScreen].
class SalaryAdvanceSettingsScreen extends StatelessWidget {
  const SalaryAdvanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleSettingsScreen(
      module: ApplicationTemplateModuleConfig.advance,
      currentRoute: AppRoutes.salaryAdvanceSettings,
    );
  }
}
