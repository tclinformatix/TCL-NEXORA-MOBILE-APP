import 'package:flutter/material.dart';
import 'package:nexora/modals/employees/employeeList/employee_bulk_operations_modal_shell.dart';
import 'package:nexora/providers/employeeProviders/employee_bulk_operations_provider.dart';

class BulkAddContactInformationModal extends StatefulWidget {
  const BulkAddContactInformationModal({super.key});

  @override
  State<BulkAddContactInformationModal> createState() => _BulkAddContactInformationModalState();
}

class _BulkAddContactInformationModalState extends State<BulkAddContactInformationModal> {
  EmployeeBulkOperationsInstructions instructions = EmployeeBulkOperationsInstructions(
    title: "How to bulk add contact information:",
    items: [
      "Select your company",
      "Download the Excel template",
      "Fill in the contact information for employees",
      "Upload the completed file"
    ],
  );

  EmployeeBulkOperationsInstructions excelRequirements = EmployeeBulkOperationsInstructions(
    title: "Excel Requirements:",
    items: [
      "employee_id: Must match existing employee IDs from selected company",
      "employee_personal_contact_no: Required - Personal phone number",
      "employee_alternative_contact_no: Optional - Alternative phone number",
      "employee_office_contact_no: Optional - Office phone number",
      "employee_personal_email: Required - Valid email format",
      "employee_office_email: Optional - Valid email format",
      "employee_present_address: Required - Current address",
      "employee_permanent_address: Required - Permanent address",
    ],
  );

  @override
  Widget build(BuildContext context) {
    return EmployeeBulkOperationsModalShell(
      icon: Icons.phone,
      title: "Bulk Add Contact Information",
      instructions: instructions,
      templateDownloadInstruction: "Download the Excel template with the required format for contact information",
      excelRequirements: excelRequirements,
      submitButtonLabel: "Upload Contact Information",
      uploadSizeLimit: 5,
      operationType: EmployeeBulkOperationType.addContactInfo,
    );
  }
}
