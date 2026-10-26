import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_list_models.dart';
import '../../../providers/employeeProviders/employee_profile_provider.dart';
import '../../../repositories/employeeRepositories/employee_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../utils/employee_widgets.dart';

/// What a tap on an employee opens: their profile, read from `{id}/detail/` — who
/// they are, where they work, how to reach them and who to call in an
/// emergency. The list row (already loaded) fills the header while the rest
/// loads. Editing an employee's records is not part of this sheet.
class EmployeeProfileSheet extends StatelessWidget {
  final EmployeeListItem employee;
  final Map<String, String>? statusLabels;

  const EmployeeProfileSheet({
    super.key,
    required this.employee,
    this.statusLabels,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EmployeeProfileProvider(
        repository: context.read<EmployeeRepository>(),
      )..load(employee.employeeId),
      child: _ProfileBody(employee: employee, statusLabels: statusLabels),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  final EmployeeListItem employee;
  final Map<String, String>? statusLabels;

  const _ProfileBody({required this.employee, required this.statusLabels});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeProfileProvider>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.person_outline_rounded,
              title: 'Employee Profile',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _Header(
                    employee: employee,
                    detail: provider.detail,
                    statusLabels: statusLabels,
                  ),
                  const SizedBox(height: 12),
                  ..._content(context, provider),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    EmployeeProfileProvider provider,
  ) {
    switch (provider.status) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const [
          SkeletonLoaderCard(height: 150),
          SkeletonLoaderCard(height: 110),
        ];
      case DataUiStatus.error:
        return [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                Text(
                  provider.error ?? 'Failed to load the employee',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => provider.load(employee.employeeId),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ];
      case DataUiStatus.empty:
      case DataUiStatus.loaded:
        final detail = provider.detail;
        if (detail == null) return const [];
        return [
          _employmentCard(detail),
          const SizedBox(height: 12),
          _placementCard(detail),
          const SizedBox(height: 12),
          _contactCard(detail),
          const SizedBox(height: 12),
          _emergencyCard(context, detail),
        ];
    }
  }

  Widget _employmentCard(EmployeeDetail detail) {
    final exitLabel = employeeExitDateLabel(detail.status);
    return InfoCardDetailed(
      icon: Icons.badge_outlined,
      color: AppTheme.primaryColor,
      title: 'Employment',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: employeeOrDash(detail.companyName),
        ),
        InfoRow(
          icon: Icons.account_tree_rounded,
          label: 'Department',
          value: employeeOrDash(detail.departmentName),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: employeeOrDash(detail.designationName),
        ),
        InfoRow(
          icon: Icons.event_note_rounded,
          label: 'Hiring Date',
          value: formatEmployeeDate(detail.hiringDate),
        ),
        InfoRow(
          icon: Icons.event_available_rounded,
          label: 'Joining Date',
          value: formatEmployeeDate(detail.joiningDate),
        ),
        if (exitLabel != null)
          InfoRow(
            icon: Icons.event_busy_rounded,
            label: exitLabel,
            value: formatEmployeeDate(detail.exitDate),
          ),
      ],
    );
  }

  Widget _placementCard(EmployeeDetail detail) {
    return InfoCardDetailed(
      icon: Icons.location_on_outlined,
      color: Colors.teal,
      title: 'Locations',
      rows: [
        InfoRow(
          icon: Icons.assignment_outlined,
          label: 'Appointment',
          value: employeeOrDash(detail.appointmentLocationName),
        ),
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Working',
          value: employeeOrDash(detail.workingLocationName),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Salary',
          value: employeeOrDash(detail.salaryLocationName),
        ),
      ],
    );
  }

  Widget _contactCard(EmployeeDetail detail) {
    return InfoCardDetailed(
      icon: Icons.contact_phone_outlined,
      color: Colors.indigo,
      title: 'Contact',
      rows: [
        InfoRow(
          icon: Icons.phone_rounded,
          label: 'Phone',
          value: employeeOrDash(detail.contactNumber),
        ),
        InfoRow(
          icon: Icons.email_outlined,
          label: 'Office Email',
          value: employeeOrDash(detail.officeEmail),
        ),
      ],
    );
  }

  Widget _emergencyCard(BuildContext context, EmployeeDetail detail) {
    final textTheme = Theme.of(context).textTheme;
    final contacts = detail.emergencyContacts;
    return InfoCardDetailed(
      icon: Icons.emergency_outlined,
      color: AppTheme.dangerColor,
      title: 'Emergency Contacts',
      rows: [
        if (contacts.isEmpty)
          Text(
            'No emergency contact on file',
            style: textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
          ),
        for (final contact in contacts)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employeeOrDash(contact.name),
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        employeeOrDash(contact.number),
                        style: textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
                GenericChip(
                  label: employeeOrDash(contact.relationship),
                  color: AppTheme.secondaryColor,
                  fontSize: textTheme.labelMedium?.fontSize,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The photo, name and the ID / status chips: from the list row until the full
/// detail arrives, then from it.
class _Header extends StatelessWidget {
  final EmployeeListItem employee;
  final EmployeeDetail? detail;
  final Map<String, String>? statusLabels;

  const _Header({
    required this.employee,
    required this.detail,
    required this.statusLabels,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final name = detail?.displayName ?? employee.displayName;
    final designation = detail?.designationName.isNotEmpty == true
        ? detail!.designationName
        : employee.designationName;
    final status = detail?.status.isNotEmpty == true
        ? detail!.status
        : employee.status;
    return Row(
      children: [
        EmployeeAvatar(
          photoUrl: detail?.photoUrl ?? employee.photoUrl,
          initials: detail?.initials ?? employee.initials,
          radius: 32,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                name,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(employeeOrDash(designation), style: textTheme.labelLarge),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  GenericChip(
                    label: employee.employeeId,
                    color: AppTheme.secondaryColor,
                    fontSize: textTheme.labelLarge?.fontSize,
                  ),
                  EmployeeStatusChip(status: status, labels: statusLabels),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
