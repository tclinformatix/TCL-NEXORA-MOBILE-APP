import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';

import '../../routes/app_routes.dart';
import '../app_shell.dart';

class AddEmployeeScreen extends StatefulWidget {
  const AddEmployeeScreen({super.key});

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  @override
  Widget build(BuildContext context) {
    return const AppShell(
      currentRoute: AppRoutes.employeesAddEmployee,
      child: CustomScrollView(
        slivers: [
          CustomSliverAppBar(title: 'Add Employee'),
          SliverFillRemaining(child: Center(child: Text("Add Employee"),),)
        ],
      ),
    );
  }
}
