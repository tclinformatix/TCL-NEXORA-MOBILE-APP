import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/add_employee_models.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_details_models.dart';
import '../../../models/employee/employee_list_models.dart';
import '../../../providers/employeeProviders/add_employee_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/exit_date_utils.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/general/chips.dart';
import 'add_employee_fields.dart';

// The seven steps an employee cannot be created without. Each reads the draft
// through the provider and writes back through `edit` (or one of the provider's
// own setters where a change moves something else).

final List<TextInputFormatter> _phoneFormatters = [
  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s()]')),
  LengthLimitingTextInputFormatter(25),
];

final DateTime _earliest = DateTime(1950);
final DateTime _latest = DateTime(2100);

// ── Basic information ───────────────────────────────────────────────────────

class BasicStep extends StatefulWidget {
  final AddEmployeeProvider provider;

  const BasicStep({super.key, required this.provider});

  @override
  State<BasicStep> createState() => _BasicStepState();
}

class _BasicStepState extends State<BasicStep> {
  final _companySearchController = TextEditingController();

  @override
  void dispose() {
    _companySearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final d = provider.draft;
    final textTheme = Theme.of(context).textTheme;
    final hasCompany = d.companyId != null;
    final exitLabel = d.exitDateLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        EmployeeFileField(
          label: 'Employee Photo (optional)',
          value: d.photo,
          extensions: employeePhotoExtensions,
          maxBytes: employeePhotoMaxBytes,
          existing: EmployeeDocument.fromUrl(d.existingPhotoUrl),
          onChanged: (file) => provider.edit((d) => d.photo = file),
        ),

        EmployeeSectionHeading(
          title: 'Placement',
          icon: Icons.apartment_rounded,
          caption: provider.isEditing
              ? 'The company and the employee ID stay as they are.'
              : 'The employee ID is generated from the company, location and '
                    'department.',
        ),
        if (provider.isEditing)
          EmployeeTextField(
            label: 'Company',
            isReadOnly: true,
            value:
                provider.companies
                    .where((company) => company.id == d.companyId)
                    .map((company) => company.name)
                    .firstOrNull ??
                '',
            onChanged: (_) {},
          )
        else
          CompanyFilterDropdown<EmployeeCompanyOption>(
            isRequired: true,
            items: provider.companies,
            displayText: (company) => company.name,
            idOf: (company) => company.id,
            selectedId: d.companyId,
            searchController: _companySearchController,
            filterLocally: true,
            onChanged: (id) {
              provider.setCompany(id as int?);
              _companySearchController.clear();
            },
          ),
        EmployeeLookupField<EmployeeLocationOption>(
          label: 'Appointment Location',
          icon: Icons.assignment_outlined,
          placeholder: 'Select Appointment Location',
          isRequired: true,
          enabled: hasCompany,
          disabledHint: 'Select a company first',
          items: provider.locations,
          displayText: (location) => location.label,
          idOf: (location) => location.id,
          selectedId: d.appointmentLocationId,
          hasMore: provider.locationsHasMore,
          isLoadingMore: provider.locationsLoadingMore,
          onLoadMore: provider.loadMoreLocations,
          onSearch: provider.searchLocations,
          onChanged: (id) => provider.setAppointmentLocation(id as int?),
        ),
        EmployeeLookupField<EmployeeLocationOption>(
          label: 'Working Location',
          icon: Icons.business_rounded,
          placeholder: 'Select Working Location',
          isRequired: true,
          enabled: hasCompany,
          disabledHint: 'Select a company first',
          items: provider.locations,
          displayText: (location) => location.label,
          idOf: (location) => location.id,
          selectedId: d.workingLocationId,
          hasMore: provider.locationsHasMore,
          isLoadingMore: provider.locationsLoadingMore,
          onLoadMore: provider.loadMoreLocations,
          onSearch: provider.searchLocations,
          onChanged: (id) => provider.setWorkingLocation(id as int?),
        ),
        EmployeeLookupField<EmployeeLocationOption>(
          label: 'Salary Location (optional)',
          icon: Icons.payments_outlined,
          placeholder: 'Select Salary Location',
          enabled: hasCompany,
          disabledHint: 'Select a company first',
          items: provider.locations,
          displayText: (location) => location.label,
          idOf: (location) => location.id,
          selectedId: d.salaryLocationId,
          hasMore: provider.locationsHasMore,
          isLoadingMore: provider.locationsLoadingMore,
          onLoadMore: provider.loadMoreLocations,
          onSearch: provider.searchLocations,
          onChanged: (id) => provider.setSalaryLocation(id as int?),
        ),
        EmployeeLookupField<EmployeeDepartmentOption>(
          label: 'Department',
          icon: Icons.account_tree_outlined,
          placeholder: 'Select Department',
          isRequired: true,
          enabled: hasCompany,
          disabledHint: 'Select a company first',
          items: provider.departments,
          displayText: (department) => department.label,
          idOf: (department) => department.id,
          selectedId: d.departmentId,
          hasMore: provider.departmentsHasMore,
          isLoadingMore: provider.departmentsLoadingMore,
          onLoadMore: provider.loadMoreDepartments,
          onSearch: provider.searchDepartments,
          onChanged: (id) => provider.setDepartment(id as int?),
        ),
        EmployeeLookupField<EmployeeDesignationOption>(
          label: 'Designation',
          icon: Icons.work_outline_rounded,
          placeholder: 'Select Designation',
          isRequired: true,
          enabled: hasCompany,
          disabledHint: 'Select a company first',
          items: provider.designations,
          displayText: (designation) => designation.label,
          idOf: (designation) => designation.id,
          selectedId: d.designationId,
          hasMore: provider.designationsHasMore,
          isLoadingMore: provider.designationsLoadingMore,
          onLoadMore: provider.loadMoreDesignations,
          onSearch: provider.searchDesignations,
          onChanged: (id) => provider.setDesignation(id as int?),
        ),

        const EmployeeSectionHeading(
          title: 'Identity',
          icon: Icons.badge_outlined,
        ),
        EmployeeTextField(
          label: 'Employee ID',
          isRequired: true,
          isReadOnly: true,
          value: d.employeeId,
          hint: provider.isEditing
              ? null
              : provider.isGeneratingId
              ? 'Generating…'
              : provider.canGenerateId
              ? 'No ID generated yet'
              : 'Select a company and a location',
          errorText: provider.idError,
          suffixIcon: provider.isEditing
              ? null
              : provider.isGeneratingId
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  tooltip: 'Generate a new ID',
                  onPressed: provider.regenerateEmployeeId,
                  icon: const Icon(Icons.autorenew_rounded),
                ),
          onChanged: (_) {},
        ),
        EmployeeTextField(
          label: 'First Name',
          isRequired: true,
          hint: 'e.g. Rahim',
          value: d.firstName,
          onChanged: (value) => provider.edit((d) => d.firstName = value),
        ),
        EmployeeTextField(
          label: 'Middle Name (optional)',
          value: d.middleName,
          onChanged: (value) => provider.edit((d) => d.middleName = value),
        ),
        EmployeeTextField(
          label: 'Last Name (optional)',
          value: d.lastName,
          onChanged: (value) => provider.edit((d) => d.lastName = value),
        ),

        const EmployeeSectionHeading(
          title: 'Employment',
          icon: Icons.event_note_rounded,
        ),
        EmployeeChoiceField(
          label: 'Employment Status',
          icon: Icons.flag_outlined,
          placeholder: 'Select Status',
          isRequired: true,
          options: provider.statuses,
          value: d.status,
          onChanged: (status) {
            if (status != null) provider.setStatus(status);
          },
        ),
        EmployeeFieldPair(
          first: EmployeeDateField(
            label: 'Hiring Date',
            isRequired: true,
            value: d.hiringDate,
            firstDate: _earliest,
            lastDate: _latest,
            onChanged: (date) => provider.edit((d) => d.hiringDate = date),
          ),
          second: EmployeeDateField(
            label: 'Joining Date',
            isRequired: true,
            value: d.joiningDate,
            initialDate: d.hiringDate,
            firstDate: _earliest,
            lastDate: _latest,
            onChanged: provider.setJoiningDate,
          ),
        ),
        if (exitLabel != null) ...[
          EmployeeDateField(
            label: exitLabel,
            isRequired: true,
            value: d.exitDate,
            initialDate: d.joiningDate,
            firstDate: _earliest,
            lastDate: _latest,
            onChanged: (date) => provider.edit((d) => d.exitDate = date),
          ),
          Text(
            d.exitDate == null
                ? 'A ${provider.statuses[d.status] ?? d.status} employee needs '
                      'the date it took effect.'
                : 'Last working day: '
                      '${formatEmployeeDate(lastWorkingDayForExitDate(d.exitDate!))} '
                      '(the day before the $exitLabel).',
            style: textTheme.labelMedium,
          ),
        ],
      ],
    );
  }
}

// ── Personal information ────────────────────────────────────────────────────

class PersonalStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const PersonalStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;
    final choices = provider.choices;
    final today = employeeToday();
    // Nobody under 18 can be hired, so the picker stops there.
    final latestBirth = DateTime(
      today.year - employeeMinimumAge,
      today.month,
      today.day,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        EmployeeChoiceField(
          label: 'Gender',
          icon: Icons.wc_rounded,
          placeholder: 'Select Gender',
          isRequired: true,
          options: choices.genders,
          value: d.gender,
          onChanged: (value) => provider.edit((d) => d.gender = value ?? ''),
        ),
        EmployeeDateField(
          label: 'Date of Birth',
          isRequired: true,
          value: d.dateOfBirth,
          initialDate: DateTime(latestBirth.year - 7, 1, 1),
          firstDate: _earliest,
          lastDate: latestBirth,
          onChanged: (date) => provider.edit((d) => d.dateOfBirth = date),
        ),
        EmployeeTextField(
          label: "Father's Name",
          isRequired: true,
          value: d.fathersName,
          onChanged: (value) => provider.edit((d) => d.fathersName = value),
        ),
        EmployeeTextField(
          label: "Mother's Name",
          isRequired: true,
          value: d.mothersName,
          onChanged: (value) => provider.edit((d) => d.mothersName = value),
        ),
        EmployeeChoiceField(
          label: 'Marital Status',
          icon: Icons.favorite_border_rounded,
          placeholder: 'Select Marital Status',
          isRequired: true,
          options: choices.maritalStatuses,
          value: d.maritalStatus,
          onChanged: (value) {
            if (value != null) provider.setMaritalStatus(value);
          },
        ),
        if (d.hasSpouse)
          EmployeeTextField(
            label: "Spouse's Name (optional)",
            value: d.spouseName,
            onChanged: (value) => provider.edit((d) => d.spouseName = value),
          ),
        EmployeeChoiceField(
          label: 'Blood Group (optional)',
          icon: Icons.bloodtype_outlined,
          placeholder: 'Not specified',
          options: choices.bloodGroups,
          value: d.bloodGroup,
          onChanged: (value) => provider.edit((d) => d.bloodGroup = value),
        ),
        EmployeeChoiceField(
          label: 'Religion (optional)',
          icon: Icons.volunteer_activism_outlined,
          placeholder: 'Not specified',
          options: choices.religions,
          value: d.religion,
          onChanged: (value) => provider.edit((d) => d.religion = value),
        ),
      ],
    );
  }
}

// ── Contact information ─────────────────────────────────────────────────────

class ContactStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const ContactStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;
    final textTheme = Theme.of(context).textTheme;
    final contacts = d.emergencyContacts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        const EmployeeSectionHeading(
          title: 'Phone & Email',
          icon: Icons.contact_phone_outlined,
          caption: 'The three numbers must be different from each other.',
        ),
        EmployeeTextField(
          label: 'Personal Contact Number',
          isRequired: true,
          hint: 'e.g. 01712345678',
          keyboardType: TextInputType.phone,
          inputFormatters: _phoneFormatters,
          value: d.personalContact,
          onChanged: (value) => provider.edit((d) => d.personalContact = value),
        ),
        EmployeeTextField(
          label: 'Alternative Contact Number (optional)',
          keyboardType: TextInputType.phone,
          inputFormatters: _phoneFormatters,
          value: d.alternativeContact,
          onChanged: (value) =>
              provider.edit((d) => d.alternativeContact = value),
        ),
        EmployeeTextField(
          label: 'Office Contact Number (optional)',
          keyboardType: TextInputType.phone,
          inputFormatters: _phoneFormatters,
          value: d.officeContact,
          onChanged: (value) => provider.edit((d) => d.officeContact = value),
        ),
        EmployeeTextField(
          label: 'Personal Email',
          isRequired: true,
          hint: 'name@example.com',
          keyboardType: TextInputType.emailAddress,
          inputFormatters: [InputFormatting.noWhitespace],
          value: d.personalEmail,
          onChanged: (value) => provider.edit((d) => d.personalEmail = value),
        ),
        EmployeeTextField(
          label: 'Office Email (optional)',
          keyboardType: TextInputType.emailAddress,
          inputFormatters: [InputFormatting.noWhitespace],
          value: d.officeEmail,
          onChanged: (value) => provider.edit((d) => d.officeEmail = value),
        ),

        const EmployeeSectionHeading(
          title: 'Addresses',
          icon: Icons.home_outlined,
        ),
        EmployeeTextField(
          label: 'Present Address',
          isRequired: true,
          minLines: 2,
          maxLines: 4,
          value: d.presentAddress,
          onChanged: provider.setPresentAddress,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          value: d.permanentSameAsPresent,
          onChanged: (value) =>
              provider.setPermanentSameAsPresent(value == true),
          title: Text('Same as present address', style: textTheme.bodySmall),
        ),
        EmployeeTextField(
          label: 'Permanent Address',
          isRequired: true,
          isReadOnly: d.permanentSameAsPresent,
          minLines: 2,
          maxLines: 4,
          value: d.permanentAddress,
          onChanged: (value) =>
              provider.edit((d) => d.permanentAddress = value),
        ),

        if (!d.validatesEmergencyContacts)
          const EmployeeNote(
            icon: Icons.info_outline_rounded,
            text:
                'Emergency contacts are added, changed and removed one by one '
                "from the Emergency Contacts section of the employee's page.",
          )
        else ...[
          EmployeeSectionHeading(
            title:
                'Emergency Contacts (${contacts.length}/$employeeMaxEmergencyContacts)',
            icon: Icons.emergency_outlined,
            caption: 'Who to call first. At least one is required.',
            trailing: contacts.length >= employeeMaxEmergencyContacts
                ? null
                : TextButton.icon(
                    onPressed: provider.addEmergencyContact,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add'),
                  ),
          ),
          for (var i = 0; i < contacts.length; i++)
            _EmergencyContactCard(
              key: ValueKey(contacts[i].key),
              provider: provider,
              contact: contacts[i],
              number: i + 1,
            ),
        ],
      ],
    );
  }
}

class _EmergencyContactCard extends StatelessWidget {
  final AddEmployeeProvider provider;
  final EmergencyContactDraft contact;
  final int number;

  const _EmergencyContactCard({
    super.key,
    required this.provider,
    required this.contact,
    required this.number,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canRemove = provider.draft.emergencyContacts.length > 1;
    final needsAddress = contact.relationship == 'Others';

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Emergency Contact #$number',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (canRemove)
                IconButton(
                  tooltip: 'Remove contact',
                  visualDensity: VisualDensity.compact,
                  color: AppTheme.dangerColor,
                  onPressed: () => provider.removeEmergencyContact(contact.key),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
            ],
          ),
          EmployeeTextField(
            label: 'Name',
            isRequired: true,
            value: contact.name,
            onChanged: (value) => provider.edit((_) => contact.name = value),
          ),
          EmployeeChoiceField(
            label: 'Relationship',
            icon: Icons.family_restroom_rounded,
            placeholder: 'Select Relationship',
            isRequired: true,
            options: provider.choices.relationships,
            value: contact.relationship.isEmpty ? null : contact.relationship,
            onChanged: (value) =>
                provider.edit((_) => contact.relationship = value ?? ''),
          ),
          EmployeeTextField(
            label: 'Contact Number',
            isRequired: true,
            keyboardType: TextInputType.phone,
            inputFormatters: _phoneFormatters,
            value: contact.number,
            onChanged: (value) => provider.edit((_) => contact.number = value),
          ),
          EmployeeTextField(
            label: needsAddress ? 'Address' : 'Address (optional)',
            isRequired: needsAddress,
            minLines: 2,
            maxLines: 3,
            value: contact.address,
            onChanged: (value) => provider.edit((_) => contact.address = value),
          ),
        ],
      ),
    );
  }
}

// ── Education ───────────────────────────────────────────────────────────────

class EducationStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const EducationStep({super.key, required this.provider});

  /// The certificates that can exist for [degree]: its own and every lower one.
  static List<EmployeeDocumentSlot> certificatesFor(String degree) {
    final index = employeeCertificateSlots.indexWhere(
      (slot) => slot.label.startsWith(degree),
    );
    return index < 0
        ? employeeCertificateSlots
        : employeeCertificateSlots.sublist(0, index + 1);
  }

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;
    final slots = certificatesFor(d.degree);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        EmployeeChoiceField(
          label: 'Highest Achieved Degree',
          icon: Icons.school_outlined,
          placeholder: 'Select Degree',
          isRequired: true,
          options: provider.choices.qualifications,
          value: d.degree,
          onChanged: (degree) => provider.edit((d) {
            d.degree = degree ?? '';
            // A certificate above the new degree is no longer asked for.
            final kept = certificatesFor(d.degree).map((s) => s.field).toSet();
            d.certificates.removeWhere((field, _) => !kept.contains(field));
          }),
        ),
        EmployeeTextField(
          label: 'Institution Name',
          isRequired: true,
          value: d.institution,
          onChanged: (value) => provider.edit((d) => d.institution = value),
        ),
        const EmployeeSectionHeading(
          title: 'Certificates (optional)',
          icon: Icons.workspace_premium_outlined,
          caption: 'Attach the scans you have, lowest degree first.',
        ),
        for (final slot in slots)
          EmployeeFileField(
            key: ValueKey(slot.field),
            label: slot.label,
            value: d.certificates[slot.field],
            existing: d.existingDocuments[slot.field],
            onChanged: (file) => provider.edit((d) {
              if (file == null) {
                d.certificates.remove(slot.field);
              } else {
                d.certificates[slot.field] = file;
              }
            }),
          ),
      ],
    );
  }
}

// ── Nationality ─────────────────────────────────────────────────────────────

class NationalityStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const NationalityStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;
    final isBangladeshi = d.nationality == 'Bangladeshi';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        EmployeeChoiceField(
          label: 'Nationality',
          icon: Icons.flag_outlined,
          placeholder: 'Select Nationality',
          isRequired: true,
          options: provider.choices.nationalities,
          value: d.nationality,
          onChanged: (value) =>
              provider.edit((d) => d.nationality = value ?? ''),
        ),
        const EmployeeNote(
          icon: Icons.info_outline_rounded,
          text:
              'At least one identity document is required: a National ID, a '
              'passport number, an SSN or a birth certificate number.',
        ),
        EmployeeTextField(
          label: 'National ID',
          hint: isBangladeshi ? '10, 13 or 17 digits' : 'Digits only',
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9\s-]')),
            LengthLimitingTextInputFormatter(25),
          ],
          value: d.nationalId,
          onChanged: (value) => provider.edit((d) => d.nationalId = value),
        ),
        EmployeeFileField(
          label: 'National ID Scanned Copy',
          extensions: employeeIdentityScanExtensions,
          value: d.nationalIdCopy,
          existing: d.existingDocuments[employeeNationalIdCopyField],
          onChanged: (file) => provider.edit((d) => d.nationalIdCopy = file),
        ),
        EmployeeTextField(
          label: 'Passport Number',
          hint: '6-30 letters or digits',
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
            LengthLimitingTextInputFormatter(30),
          ],
          value: d.passportNumber,
          onChanged: (value) => provider.edit((d) => d.passportNumber = value),
        ),
        EmployeeFileField(
          label: 'Passport Scanned Copy',
          extensions: employeeIdentityScanExtensions,
          value: d.passportCopy,
          existing: d.existingDocuments[employeePassportCopyField],
          onChanged: (file) => provider.edit((d) => d.passportCopy = file),
        ),
        EmployeeTextField(
          label: 'SSN',
          value: d.ssn,
          onChanged: (value) => provider.edit((d) => d.ssn = value),
        ),
        EmployeeTextField(
          label: 'Birth Certificate Number',
          inputFormatters: [LengthLimitingTextInputFormatter(30)],
          value: d.birthCertificateNumber,
          onChanged: (value) =>
              provider.edit((d) => d.birthCertificateNumber = value),
        ),
        EmployeeFileField(
          label: 'Other Nationality Document',
          value: d.otherDocument,
          existing: d.existingDocuments[employeeOtherDocumentField],
          onChanged: (file) => provider.edit((d) => d.otherDocument = file),
        ),
      ],
    );
  }
}

// ── Salary structure ────────────────────────────────────────────────────────

class SalaryStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const SalaryStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;
    final structure = provider.selectedSalaryStructure;
    final textTheme = Theme.of(context).textTheme;
    // An override has to be of the structure's own kind.
    final showBase =
        structure == null || structure.isBaseSalary || !structure.isHourlyRate;
    final showHourly =
        structure == null || structure.isHourlyRate || !structure.isBaseSalary;
    final decimals = [InputFormatting.toDecimalPlaces()];
    const amountKeyboard = TextInputType.numberWithOptions(decimal: true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        EmployeeLookupField<EmployeeSalaryStructureOption>(
          label: 'Salary Structure',
          icon: Icons.payments_outlined,
          placeholder: 'Select Salary Structure',
          isRequired: true,
          enabled: d.companyId != null,
          disabledHint: 'Select a company in Basic Info first',
          items: provider.salaryStructures,
          displayText: (option) => option.label,
          idOf: (option) => option.id,
          selectedId: d.salaryStructureId,
          hasMore: provider.salaryStructuresHasMore,
          isLoadingMore: provider.salaryStructuresLoadingMore,
          onLoadMore: provider.loadMoreSalaryStructures,
          onSearch: provider.searchSalaryStructures,
          onChanged: (id) => provider.setSalaryStructure(id as int?),
        ),
        if (structure != null)
          EmployeeNote(
            icon: Icons.account_balance_wallet_outlined,
            color: AppStatusColors.hue(AccentHue.teal),
            text: structure.isHourlyRate && !structure.isBaseSalary
                ? '${structure.name} pays ${structure.hourlyRateText} per hour. '
                      'Leave the override empty to use it.'
                : '${structure.name} pays a base salary of '
                      '${structure.baseSalaryText ?? '—'}. Leave the override '
                      'empty to use it.',
          ),

        EmployeeSectionHeading(
          title: 'Effective Period',
          icon: Icons.date_range_rounded,
          caption: d.separateSchedulePeriod
              ? null
              : 'The work schedule runs for the same period as the salary '
                    'structure.',
        ),
        EmployeeFieldPair(
          first: EmployeeDateField(
            label: 'Effective From',
            isRequired: true,
            value: d.effectiveFrom,
            initialDate: d.joiningDate,
            firstDate: _earliest,
            lastDate: _latest,
            onChanged: (date) => provider.edit((d) => d.effectiveFrom = date),
          ),
          second: EmployeeDateField(
            label: 'Effective To',
            value: d.effectiveTo,
            initialDate: d.effectiveFrom,
            firstDate: _earliest,
            lastDate: _latest,
            onChanged: (date) => provider.edit((d) => d.effectiveTo = date),
          ),
        ),

        const EmployeeSectionHeading(
          title: 'Override (optional)',
          icon: Icons.tune_rounded,
          caption: 'Pay this employee something other than the structure pays.',
        ),
        if (showBase)
          EmployeeTextField(
            label: 'Custom Base Salary',
            hint: 'e.g. 30000.00',
            keyboardType: amountKeyboard,
            inputFormatters: decimals,
            value: d.customBaseSalary,
            onChanged: (value) =>
                provider.edit((d) => d.customBaseSalary = value),
          ),
        if (showHourly)
          EmployeeTextField(
            label: 'Custom Hourly Rate',
            hint: 'e.g. 150.00',
            keyboardType: amountKeyboard,
            inputFormatters: decimals,
            value: d.customHourlyRate,
            onChanged: (value) =>
                provider.edit((d) => d.customHourlyRate = value),
          ),
        if (showBase && showHourly)
          Text(
            'Fill in one of the two, not both.',
            style: textTheme.labelMedium,
          ),
        EmployeeTextField(
          label: 'Remarks (optional)',
          minLines: 2,
          maxLines: 4,
          value: d.salaryRemarks,
          onChanged: (value) => provider.edit((d) => d.salaryRemarks = value),
        ),
      ],
    );
  }
}

// ── Work schedule ───────────────────────────────────────────────────────────

class ScheduleStep extends StatelessWidget {
  final AddEmployeeProvider provider;

  const ScheduleStep({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.draft;
    final shift = provider.selectedWorkShift;
    final textTheme = Theme.of(context).textTheme;
    final shifts = provider.workShifts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        EmployeeChoiceField(
          label: 'Work Shift',
          icon: Icons.schedule_rounded,
          placeholder: 'Select Work Shift',
          isRequired: true,
          options: {for (final option in shifts) '${option.id}': option.label},
          value: d.workShiftId?.toString(),
          onChanged: (id) =>
              provider.edit((d) => d.workShiftId = int.tryParse(id ?? '')),
        ),
        if (provider.workShiftsFailed)
          const EmployeeNote(
            icon: Icons.error_outline_rounded,
            color: AppTheme.dangerColor,
            text:
                'The work shifts could not be loaded, so none can be chosen. '
                'Open the page again to retry.',
          )
        else if (shifts.isEmpty)
          EmployeeNote(
            icon: Icons.info_outline_rounded,
            color: AppStatusColors.base(StatusTone.warning),
            text:
                'No work shift is set up yet. Create one before adding an employee.',
          ),
        if (shift != null)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              GenericChip(
                label: shift.flexibleHours
                    ? 'Flexible hours'
                    : '${shift.startTime} - ${shift.endTime}',
                color: AppStatusColors.base(StatusTone.neutral),
                fontSize: textTheme.labelLarge?.fontSize,
              ),
              if (shift.isNightShift)
                GenericChip(
                  label: 'Night shift',
                  color: AppStatusColors.hue(AccentHue.indigo),
                  fontSize: textTheme.labelLarge?.fontSize,
                ),
            ],
          ),
        EmployeeSwitchTile(
          title: 'Current schedule',
          subtitle: d.separateSchedulePeriod
              ? 'Only one schedule is current; making this one current '
                    'replaces the other.'
              : 'The employee works this shift from the first day.',
          value: d.scheduleIsCurrent,
          onChanged: (value) =>
              provider.edit((d) => d.scheduleIsCurrent = value),
        ),
        if (d.separateSchedulePeriod) ...[
          const EmployeeSectionHeading(
            title: 'Effective Period',
            icon: Icons.date_range_rounded,
          ),
          EmployeeFieldPair(
            first: EmployeeDateField(
              label: 'Effective From',
              isRequired: true,
              value: d.scheduleEffectiveFrom,
              initialDate: d.joiningDate,
              firstDate: _earliest,
              lastDate: _latest,
              onChanged: (date) =>
                  provider.edit((d) => d.scheduleEffectiveFrom = date),
            ),
            second: EmployeeDateField(
              label: 'Effective To',
              value: d.scheduleEffectiveTo,
              initialDate: d.scheduleEffectiveFrom,
              firstDate: _earliest,
              lastDate: _latest,
              onChanged: (date) =>
                  provider.edit((d) => d.scheduleEffectiveTo = date),
            ),
          ),
        ] else ...[
          EmployeeNote(
            icon: Icons.date_range_rounded,
            text: d.effectiveFrom == null
                ? 'The schedule starts on the salary Effective From date, which '
                      'is not set yet.'
                : 'Runs from ${formatEmployeeDate(d.effectiveFrom)} '
                      '${d.effectiveTo == null ? 'with no end date' : 'to ${formatEmployeeDate(d.effectiveTo)}'}'
                      ' — the period of the salary structure.',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => provider.goToStep(AddEmployeeStep.salary),
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: const Text('Change the period in Salary Structure'),
            ),
          ),
        ],
      ],
    );
  }
}
