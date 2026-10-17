import 'package:material_ui/material_ui.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../routes/app_routes.dart';
import '../applicationTemplates/module_settings_screen.dart';

/// Loan Settings — the company's document rules (including whether loans
/// charge interest) and application templates. See [ModuleSettingsScreen].
class LoanSettingsScreen extends StatelessWidget {
  const LoanSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleSettingsScreen(
      module: ApplicationTemplateModuleConfig.loan,
      currentRoute: AppRoutes.loanSettings,
    );
  }
}
