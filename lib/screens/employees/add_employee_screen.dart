import 'package:flutter/material.dart';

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
    return AppShell(
      currentRoute: AppRoutes.employeesAddEmployee,
      title: 'Add Employee',
      child: const Column(
        children: [
          Expanded(child: Center(child: Text("Add Employee"),),)
        ],
      ),
    );
  }
}
