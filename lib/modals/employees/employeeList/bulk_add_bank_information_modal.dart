import 'package:flutter/material.dart';
import 'package:nexora/modals/employees/employeeList/employee_bulk_operations_modal_shell.dart';
import 'package:nexora/providers/employeeProviders/employee_bulk_operations_provider.dart';

class BulkAddBankInformationModal extends StatefulWidget {
  const BulkAddBankInformationModal({super.key});

  @override
  State<BulkAddBankInformationModal> createState() => _BulkAddBankInformationModalState();
}

class _BulkAddBankInformationModalState extends State<BulkAddBankInformationModal> {
  EmployeeBulkOperationsInstructions instructions = EmployeeBulkOperationsInstructions(
    title: "How to bulk add bank information:",
    items: [
      "Select your company",
      "Download the Excel template",
      "Fill in the bank information for employees",
      "Upload the completed file"
    ],
  );

  EmployeeBulkOperationsInstructions excelRequirements = EmployeeBulkOperationsInstructions(
    title: "Excel Requirements:",
    items: [
      "employee_id: Must match existing employee IDs from selected company",
      "bank_name: Name of the bank",
      "branch_name: Branch name",
      "bank_address: Bank address",
      "account_holder_name: Account holder name",
      "account_number: Bank account number",
      "account_type: Account type (Savings, Salary, Current, etc.)",
    ],
  );

  @override
  Widget build(BuildContext context) {
    return EmployeeBulkOperationsModalShell(
      icon: Icons.credit_card,
      title: "Bulk Add bank Information",
      instructions: instructions,
      templateDownloadInstruction: "Download the Excel template with the required format for bank information",
      excelRequirements: excelRequirements,
      submitButtonLabel: "Upload bank Information",
      uploadSizeLimit: 5,
      operationType: EmployeeBulkOperationType.addBankInfo,
    );
  }
}
