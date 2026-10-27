import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/employee/add_employee_models.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../providers/employeeProviders/add_employee_provider.dart';
import 'add_employee_fields.dart';

// The four steps that can be left out. Skipping one empties it; one that is
// started has to be finished before the employee can be created.

final DateTime _earliest = DateTime(1950);

/// "Nothing needed here" line every optional step starts with.
class _OptionalNote extends StatelessWidget {
  final String text;

  const _OptionalNote(this.text);

  @override
  Widget build(BuildContext context) =>
      EmployeeNote(icon: Icons.info_outline_rounded, text: text);
}

// ── Work experience ─────────────────────────────────────────────────────────

class ExperienceStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const ExperienceStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;
    final today = employeeToday();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        const _OptionalNote(
          'Previous employment is optional. Skip this step if the employee has '
          'none to declare.',
        ),
        EmployeeTextField(
          label: 'Previous Organization',
          value: d.previousOrganization,
          onChanged: (value) =>
              provider.edit((d) => d.previousOrganization = value),
        ),
        EmployeeTextField(
          label: 'Previous Designation',
          value: d.previousDesignation,
          onChanged: (value) =>
              provider.edit((d) => d.previousDesignation = value),
        ),
        EmployeeFieldPair(
          first: EmployeeDateField(
            label: 'Joining Date',
            value: d.previousJoiningDate,
            firstDate: _earliest,
            lastDate: today,
            onChanged: (date) =>
                provider.edit((d) => d.previousJoiningDate = date),
          ),
          second: EmployeeDateField(
            label: 'Leaving Date',
            value: d.previousLeavingDate,
            initialDate: d.previousJoiningDate,
            firstDate: _earliest,
            lastDate: today,
            onChanged: (date) =>
                provider.edit((d) => d.previousLeavingDate = date),
          ),
        ),
        EmployeeFileField(
          label: 'Experience Certificate',
          value: d.experienceCertificate,
          existing: d.existingDocuments[employeeExperienceCertificateField],
          onChanged: (file) =>
              provider.edit((d) => d.experienceCertificate = file),
        ),
      ],
    );
  }
}

// ── Bank information ────────────────────────────────────────────────────────

class BankStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const BankStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        const _OptionalNote(
          'Bank details are optional, but once you start they need the bank, '
          'branch, account holder and account number.',
        ),
        EmployeeTextField(
          label: 'Bank Name',
          value: d.bankName,
          onChanged: (value) => provider.edit((d) => d.bankName = value),
        ),
        EmployeeTextField(
          label: 'Branch Name',
          value: d.branchName,
          onChanged: (value) => provider.edit((d) => d.branchName = value),
        ),
        EmployeeTextField(
          label: 'Account Holder Name',
          value: d.accountHolder,
          onChanged: (value) => provider.edit((d) => d.accountHolder = value),
        ),
        EmployeeTextField(
          label: 'Account Number',
          hint: '6-50 digits, hyphens allowed',
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')),
            LengthLimitingTextInputFormatter(50),
          ],
          value: d.accountNumber,
          onChanged: (value) => provider.edit((d) => d.accountNumber = value),
        ),
        EmployeeChoiceField(
          label: 'Account Type',
          icon: Icons.account_balance_outlined,
          placeholder: 'Select Account Type',
          options: provider.choices.accountTypes,
          value: d.accountType,
          onChanged: (value) =>
              provider.edit((d) => d.accountType = value ?? 'Salary'),
        ),
        EmployeeTextField(
          label: 'Bank Address',
          minLines: 2,
          maxLines: 3,
          value: d.bankAddress,
          onChanged: (value) => provider.edit((d) => d.bankAddress = value),
        ),
      ],
    );
  }
}

// ── Medical history ─────────────────────────────────────────────────────────

class MedicalStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const MedicalStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        const _OptionalNote(
          'Switch on every condition the employee has. Skip this step if there '
          'is nothing to declare.',
        ),
        EmployeeSwitchTile(
          title: 'Asthma',
          value: d.asthma,
          onChanged: (value) => provider.edit((d) => d.asthma = value),
        ),
        EmployeeSwitchTile(
          title: 'Diabetes',
          value: d.diabetes,
          onChanged: (value) => provider.edit((d) => d.diabetes = value),
        ),
        EmployeeSwitchTile(
          title: 'Heart disease',
          value: d.heartDisease,
          onChanged: (value) => provider.edit((d) => d.heartDisease = value),
        ),
        EmployeeSwitchTile(
          title: 'Epilepsy',
          value: d.epilepsy,
          onChanged: (value) => provider.edit((d) => d.epilepsy = value),
        ),
        EmployeeSwitchTile(
          title: 'Kidney disease',
          value: d.kidneyDisease,
          onChanged: (value) => provider.edit((d) => d.kidneyDisease = value),
        ),
        EmployeeSwitchTile(
          title: 'Blood pressure',
          value: d.bloodPressure,
          onChanged: (value) => provider.edit((d) => d.bloodPressure = value),
        ),
        const SizedBox(height: 8),
        EmployeeTextField(
          label: 'Allergies',
          hint: 'e.g. Penicillin, peanuts',
          minLines: 2,
          maxLines: 4,
          value: d.allergy,
          onChanged: (value) => provider.edit((d) => d.allergy = value),
        ),
      ],
    );
  }
}

// ── Police case ─────────────────────────────────────────────────────────────

class PoliceStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const PoliceStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        const _OptionalNote(
          'Only declare a case if there is one. Skip this step otherwise.',
        ),
        EmployeeSwitchTile(
          title: 'Has a police case history',
          value: d.policeCase,
          onChanged: (value) => provider.edit((d) {
            d.policeCase = value;
            if (!value) d.policeDescription = '';
          }),
        ),
        if (d.policeCase)
          EmployeeTextField(
            label: 'Case Description',
            isRequired: true,
            hint: 'At least $employeeMinimumCaseDescription characters',
            minLines: 3,
            maxLines: 6,
            value: d.policeDescription,
            onChanged: (value) =>
                provider.edit((d) => d.policeDescription = value),
          ),
      ],
    );
  }
}
