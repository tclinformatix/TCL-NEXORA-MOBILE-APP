import 'package:flutter/material.dart';
import 'package:nexora/modals/employees/employeeList/employee_bulk_operations_modal_shell.dart';
import 'package:nexora/providers/employeeProviders/employee_bulk_operations_provider.dart';

class BulkAddEmployeesModal extends StatefulWidget {
  const BulkAddEmployeesModal({super.key});

  @override
  State<BulkAddEmployeesModal> createState() => _BulkAddEmployeesModalState();
}

class _BulkAddEmployeesModalState extends State<BulkAddEmployeesModal> {
  EmployeeBulkOperationsInstructions instructions = EmployeeBulkOperationsInstructions(
    title: "How to bulk add employees:",
    items: [
      "Select your company",
      "Download the Excel template",
      "Fill in employee information in the template",
      "Upload the completed file"
    ],
  );

  @override
  Widget build(BuildContext context) {
    return EmployeeBulkOperationsModalShell(
      icon: Icons.person_add_alt_rounded,
      title: "Bulk Add Employees",
      instructions: instructions,
      templateDownloadInstruction: "Download the Excel template with your company's departments, designations, and locations",
      submitButtonLabel: "Upload Employees",
      uploadSizeLimit: 10,
      operationType: EmployeeBulkOperationType.addEmployees,
    );
  }
}
