import 'package:material_ui/material_ui.dart';
import 'package:nexora/modals/employees/employeeList/employee_bulk_operations_modal_shell.dart';
import 'package:nexora/providers/employeeProviders/employee_bulk_operations_provider.dart';

class BulkAddBankInformationModal extends StatelessWidget {
  const BulkAddBankInformationModal({super.key});

  @override
  Widget build(BuildContext context) {
    return EmployeeBulkOperationsModalShell(
      icon: Icons.credit_card,
      title: "Bulk Add bank Information",
      instructions: EmployeeBulkOperationsInstructions(
        title: "How to bulk add bank information:",
        items: [
          "Select your company",
          "Download the Excel template",
          "Fill in the bank information for employees",
          "Upload the completed file"
        ],
      ),
      templateDownloadInstruction: "Download the Excel template with the required format for bank information",
      excelRequirements: EmployeeBulkOperationsInstructions(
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
      ),
      submitButtonLabel: "Upload bank Information",
      uploadSizeLimit: 5,
      operationType: EmployeeBulkOperationType.addBankInfo,
    );
  }
}
