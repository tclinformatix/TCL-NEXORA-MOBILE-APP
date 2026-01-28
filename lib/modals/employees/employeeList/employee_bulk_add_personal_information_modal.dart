import 'package:flutter/material.dart';
import 'package:nexora/modals/employees/employeeList/employee_bulk_operations_modal_shell.dart';

class EmployeeBulkAddPersonalInformationModal extends StatefulWidget {
  const EmployeeBulkAddPersonalInformationModal({super.key});

  @override
  State<EmployeeBulkAddPersonalInformationModal> createState() => _EmployeeBulkAddPersonalInformationModalState();
}

class _EmployeeBulkAddPersonalInformationModalState extends State<EmployeeBulkAddPersonalInformationModal> {
  EmployeeBulkOperationsInstructions instructions = EmployeeBulkOperationsInstructions(
    title: "How to bulk add personal information:",
    items: [
      "Select your company",
      "Download the Excel template",
      "Fill in the personal information for employees",
      "Upload the completed file"
    ],
  );

  EmployeeBulkOperationsInstructions excelRequirements = EmployeeBulkOperationsInstructions(
    title: "Excel Requirements:",
    items: [
      "employee_id: Must match existing employee IDs from selected company",
      "employee_gender: male, female, other, prefer_not_to_say",
      "employee_fathers_name: Required",
      "employee_mothers_name: Required",
      "employee_marital_status: Single, Married, Divorced, Widowed, Widower",
      "employee_spouse_name: Required for married employees",
      "employee_blood_group: A+, A-, B+, B-, AB+, AB-, O+, O-",
      "employee_date_of_birth: YYYY-MM-DD format",
    ],
  );

  @override
  Widget build(BuildContext context) {
    return EmployeeBulkOperationsModalShell(
      icon: Icons.contact_mail_outlined,
      title: "Bulk Add Personal Information",
      instructions: instructions,
      templateDownloadInstruction: "Download the Excel template with the required format for personal information",
      excelRequirements: excelRequirements,
    );
  }
}
