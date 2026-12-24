import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../models/employee/add_employee_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_details_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../providers/attendanceProviders/employee_report_source.dart';
import '../../providers/employeeProviders/edit_employee_provider.dart';
import '../../providers/employeeProviders/employee_details_provider.dart';
import '../../providers/employeeProviders/employees_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/exit_date_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/layout/master_detail_layout.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../profile_picture_preview_screen.dart';
import 'edit_employee_screen.dart';
import 'employee_reporting_tab.dart';
import 'modals/employee_attendance_reports_sheet.dart';
import 'modals/employee_emergency_contact_modal.dart';
import 'modals/employee_payroll_export_modal.dart';
import 'utils/add_employee_fields.dart';
import 'utils/employee_details_widgets.dart';
import 'utils/employee_widgets.dart';
import 'utils/hierarchy_navigation.dart';

/// Employee Details: one employee on a page of their own, in the sections the
/// web has (Basic Info, Nationality & ID, Contact & Address, Education &
/// Career, Bank Details, Salary Structure, Work Schedule, Compliance & Health).
/// A section reads its records the first time it is opened. Each record has its
/// own history menu and, for those who may update, an edit button that opens
/// the Edit Employee form on its step. The button at the bottom holds what can
/// be done to the employee as a whole: edit, delete, export the payroll
/// statement and the attendance reports.
class EmployeeDetailsScreen extends StatefulWidget {
  final String employeeId;

  /// The section the page opens on, when it should not be the first.
  final EmployeeSection initialSection;

  const EmployeeDetailsScreen({
    super.key,
    required this.employeeId,
    this.initialSection = EmployeeSection.basic,
  });

  @override
  State<EmployeeDetailsScreen> createState() => _EmployeeDetailsScreenState();
}

class _EmployeeDetailsScreenState extends State<EmployeeDetailsScreen>
    with TickerProviderStateMixin {
  /// Every section but Reporting, which needs the `employee-hierarchy`
  /// permission and so is added once the check has answered.
  static final _baseSections = [
    for (final section in EmployeeSection.values)
      if (section != EmployeeSection.reporting) section,
  ];

  List<EmployeeSection> _sections = _baseSections;
  late TabController _tabs = _newTabs(initialIndex: 0);

  TabController _newTabs({required int initialIndex}) => TabController(
    length: _sections.length,
    vsync: this,
    initialIndex: initialIndex,
  )..addListener(_onTabChanged);

  /// Offers (or withdraws) the Reporting tab to match the permission, opening on
  /// [EmployeeDetailsScreen.initialSection] when it is there. Called while the
  /// page is still a skeleton, so no tab bar is built on the old controller.
  void _syncTabs(bool withReporting) {
    final sections = [
      ..._baseSections,
      if (withReporting) EmployeeSection.reporting,
    ];
    final wanted = sections.indexOf(widget.initialSection);
    if (sections.length == _sections.length &&
        _tabs.index == 0 &&
        wanted <= 0) {
      return;
    }
    final old = _tabs..removeListener(_onTabChanged);
    old.dispose();
    setState(() {
      _sections = sections;
      _tabs = _newTabs(initialIndex: wanted < 0 ? 0 : wanted);
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = context.read<EmployeeDetailsProvider>();
    provider.resetDataAndState();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    _syncTabs(provider.hasReportingPermission);
    await provider.load(widget.employeeId);
    if (!mounted || provider.detailStatus != DataUiStatus.loaded) return;
    await provider.openSection(_sections[_tabs.index]);
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging) return;
    final provider = context.read<EmployeeDetailsProvider>();
    if (provider.detailStatus == DataUiStatus.loaded) {
      provider.openSection(_sections[_tabs.index]);
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Opens the Edit Employee form on [step]; the page reads what it changed on
  /// the way back.
  Future<void> _edit([AddEmployeeStep step = AddEmployeeStep.basic]) async {
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeesEditEmployee,
      arguments: EmployeeEditArgs(employeeId: widget.employeeId, step: step),
    );
    if (!mounted) return;
    await context.read<EmployeeDetailsProvider>().refresh();
  }

  /// Opens another employee's page (from the org chart). The page shares its
  /// provider with this one, so this one reads its own employee again on return.
  Future<void> _openEmployee(String employeeId) async {
    await openEmployeeReporting(employeeId);
    if (mounted) await _load();
  }

  Future<void> _delete(EmployeeDetail employee) async {
    final provider = context.read<EmployeeDetailsProvider>();
    final deleted = await confirmEmployeeDelete(
      context,
      title: 'Delete Employee',
      message:
          'Delete ${employee.displayName} (${employee.employeeId})? Their '
          'record and everything filed under it will be removed.',
      onDelete: provider.deleteEmployee,
    );
    if (deleted && mounted) closeDetails(context, true);
  }

  /// The photo on its own, with Change Photo for those who may update.
  void _viewPhoto(EmployeeDetail employee) {
    final provider = context.read<EmployeeDetailsProvider>();
    Navigator.of(context).push(
      profilePicturePreviewRoute(
        source: provider,
        pictureUrl: () => provider.detail?.photoUrl,
        isUploading: () => provider.isUploadingPhoto,
        onChangePhoto: provider.hasUpdatePermission ? _changePhoto : null,
        heroTag: employeePictureHeroTag(employee.employeeId),
      ),
    );
  }

  Future<void> _changePhoto() async {
    final file = await pickProfilePicture();
    if (file == null || !mounted) return;
    await context.read<EmployeeDetailsProvider>().uploadPhoto(file);
  }

  void _exportPayroll() {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const EmployeePayrollExportModal(),
    );
  }

  Future<void> _openAttendanceReports(
    EmployeeDetail employee,
    EmployeeDetailsProvider provider,
  ) async {
    final companyId = employee.companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'The employee\'s company is needed for the reports',
        type: ToastType.error,
      );
      return;
    }
    await showEmployeeAttendanceReports(
      context,
      subject: EmployeeReportSubject(
        employeeId: employee.employeeId,
        name: employee.displayName,
        designation: employee.designationName,
        department: employee.departmentName,
      ),
      companyId: companyId,
      companyName: employee.companyName,
      canExportPdf: provider.hasPdfExportPermission,
      canExportExcel: provider.hasExcelExportPermission,
    );
  }

  Future<void> _editContact(
    EmployeeDetailsProvider provider,
    List<EmployeeEmergencyContact> contacts, [
    EmployeeEmergencyContact? contact,
  ]) async {
    final own = provider.contact.data;
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeEmergencyContactModal(
        contact: contact,
        relationships: context
            .read<EditEmployeeProvider>()
            .choices
            .relationships,
        ownNumbers: {
          if (own != null) own.personalContact,
          if (own?.alternativeContact != null) own!.alternativeContact!,
          if (provider.detail?.contactNumber != null)
            provider.detail!.contactNumber!,
        },
        otherNumbers: {
          for (final other in contacts)
            if (other.id != contact?.id) other.number,
        },
        onSave: (fields) => provider.saveEmergencyContact(
          contactId: contact?.id,
          fields: fields,
        ),
      ),
    );
  }

  Future<void> _removeContact(
    EmployeeDetailsProvider provider,
    EmployeeEmergencyContact contact,
  ) async {
    await confirmEmployeeDelete(
      context,
      title: 'Remove Emergency Contact',
      message: 'Remove ${contact.name} from the emergency contacts?',
      onDelete: () => provider.deleteEmergencyContact(contact),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeDetailsProvider>();
    final employee = provider.detail;
    final ready =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission &&
        provider.detailStatus == DataUiStatus.loaded &&
        employee != null;

    return Scaffold(
      floatingActionButton: ready ? _buildFab(provider, employee) : null,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            // In a list's details pane the bar leads with its close button.
            leading: DetailsPaneScope.maybeOf(context) != null
                ? null
                : IconButton(
                    tooltip: 'Back',
                    onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
            title: 'Employee Details',
            subtitle: employee == null
                ? widget.employeeId
                : '${employee.displayName} · ${employee.employeeId}',
            appBarBottomWidget: ready
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                    child: TabBar(
                      controller: _tabs,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [
                        for (final section in _sections)
                          TabHeader(title: section.label, icon: section.icon),
                      ],
                    ),
                  )
                : null,
          ),
        ],
        body: SafeArea(
          top: false,
          child: ready
              ? TabBarView(
                  controller: _tabs,
                  children: [
                    for (final section in _sections)
                      if (section == EmployeeSection.reporting)
                        EmployeeReportingTab(
                          key: PageStorageKey(section),
                          employeeId: employee.employeeId,
                          employeeName: employee.displayName,
                          companyId: employee.companyId,
                          onOpenEmployee: _openEmployee,
                        )
                      else
                        _SectionPage(
                          key: PageStorageKey(section),
                          onRefresh: provider.refresh,
                          children: _sectionCards(section, provider, employee),
                        ),
                  ],
                )
              : _stateBody(provider),
        ),
      ),
    );
  }

  /// What the page shows until the employee is there: the skeleton, the refusal
  /// or the error.
  Widget _stateBody(EmployeeDetailsProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 5, itemHeight: 140);
    }
    if (!provider.hasViewPermission) {
      return Center(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.employee,
            PermissionAction.view,
          ),
        ),
      );
    }
    if (provider.detailStatus == DataUiStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                provider.detailError ?? 'Failed to load the employee',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    return const GenericSkeletonLoader(itemCount: 5, itemHeight: 140);
  }

  Widget? _buildFab(EmployeeDetailsProvider provider, EmployeeDetail employee) {
    final actions = <ActionButton>[
      if (provider.hasViewPermission)
        ActionButton(
          onPressed: () => _openAttendanceReports(employee, provider),
          icon: Icons.assessment_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Attendance Reports',
        ),
      if (provider.hasExportPermission)
        ActionButton(
          onPressed: _exportPayroll,
          icon: Icons.request_quote_rounded,
          color: context.statusColors.solidBackground(
            AppStatusColors.base(StatusTone.success),
          ),
          tooltip: 'Export Payroll',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _delete(employee),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Employee',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: _edit,
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Employee',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.first;
      return FloatingActionButton(
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        backgroundColor: action.color,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  // ── Sections ──────────────────────────────────────────────────────────────

  List<Widget> _sectionCards(
    EmployeeSection section,
    EmployeeDetailsProvider provider,
    EmployeeDetail employee,
  ) {
    return switch (section) {
      EmployeeSection.basic => [
        EmployeeProfileHeader(
          employee: employee,
          statusLabels: context.read<EmployeesProvider>().statuses,
          onViewPhoto: () => _viewPhoto(employee),
          isUploadingPhoto: provider.isUploadingPhoto,
        ),
        _employmentCard(provider, employee),
        _statusChangesCard(provider),
        _personalCard(provider, employee),
      ],
      EmployeeSection.nationality => [_nationalityCard(provider, employee)],
      EmployeeSection.contact => [
        _contactCard(provider, employee),
        _emergencyCard(provider, employee),
      ],
      EmployeeSection.educationCareer => [
        _educationCard(provider, employee),
        _experienceCard(provider, employee),
      ],
      EmployeeSection.bank => [_bankCard(provider, employee)],
      EmployeeSection.salary => [_salaryCard(provider, employee)],
      EmployeeSection.schedule => [_scheduleCard(provider, employee)],
      EmployeeSection.compliance => [
        _medicalCard(provider, employee),
        _policeCard(provider, employee),
      ],
      // Drawn by its own tab, not by cards.
      EmployeeSection.reporting => const [],
    };
  }

  /// A record's card: heading with history menu and edit button, and the body
  /// for its [state] (reading, refused, absent, or [facts]).
  Widget _recordCard<T extends Object>({
    required EmployeeSubsection subsection,
    required EmployeeDetailsProvider provider,
    required EmployeeDetail employee,
    required EmployeeRecordState<T> state,
    required String missingText,
    required Widget Function(T data) builder,
    String? recordId,
  }) {
    final step = employeeEditStepOf(subsection);
    final canEdit = provider.hasUpdatePermission && step != null;
    final canAdd = provider.hasCreatePermission && step != null;
    return EmployeeSubsectionCard(
      subsection: subsection,
      recordId: state.isReady ? (recordId ?? employee.employeeId) : null,
      holder: employee.displayName,
      canEdit: canEdit && state.isReady,
      onEdit: step == null ? null : () => _edit(step),
      child: EmployeeRecordBody<T>(
        state: state,
        subsection: subsection,
        missingText: missingText,
        onRetry: () => provider.reloadRecord(subsection),
        onAdd: canAdd && state.isMissing ? () => _edit(step) : null,
        builder: builder,
      ),
    );
  }

  Widget _employmentCard(
    EmployeeDetailsProvider provider,
    EmployeeDetail employee,
  ) {
    final exitLabel = employeeExitDateLabel(employee.status);
    final exit = employee.exitDate;
    return EmployeeSubsectionCard(
      subsection: EmployeeSubsection.employment,
      recordId: employee.employeeId,
      holder: employee.displayName,
      canEdit: provider.hasUpdatePermission,
      onEdit: () => _edit(AddEmployeeStep.basic),
      child: EmployeeFacts(
        children: [
          EmployeeFactRow(label: 'Employee ID', value: employee.employeeId),
          EmployeeFactRow(label: 'Full Name', value: employee.fullName),
          EmployeeFactRow(label: 'Company', value: employee.companyName),
          EmployeeFactRow(label: 'Department', value: employee.departmentName),
          EmployeeFactRow(
            label: 'Designation',
            value: employee.designationName,
          ),
          EmployeeFactRow(
            label: 'Appointment Location',
            value: employee.appointmentLocationName,
          ),
          EmployeeFactRow(
            label: 'Working Location',
            value: employee.workingLocationName,
          ),
          EmployeeFactRow(
            label: 'Salary Location',
            value: employee.salaryLocationName,
          ),
          EmployeeFactRow(
            label: 'Hiring Date',
            value: formatEmployeeDate(employee.hiringDate),
          ),
          EmployeeFactRow(
            label: 'Joining Date',
            value: formatEmployeeDate(employee.joiningDate),
          ),
          if (exit != null && exitLabel != null) ...[
            EmployeeFactRow(label: exitLabel, value: formatEmployeeDate(exit)),
            EmployeeFactRow(
              label: 'Last Working Day',
              value: formatEmployeeDate(lastWorkingDayForExitDate(exit)),
            ),
          ],
          EmployeeFactRow(label: 'Phone', value: employee.contactNumber),
          EmployeeFactRow(label: 'Office Email', value: employee.officeEmail),
        ],
      ),
    );
  }

  Widget _statusChangesCard(EmployeeDetailsProvider provider) {
    final theme = Theme.of(context);
    final labels = context.read<EmployeesProvider>().statuses;
    Widget body;
    switch (provider.statusChangesStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        body = const SkeletonLoaderCard(height: 80);
      case DataUiStatus.error:
        body = Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                provider.statusChangesError ?? 'Failed to load the changes',
                style: theme.textTheme.labelLarge,
              ),
            ),
            TextButton(
              onPressed: provider.loadStatusChanges,
              child: const Text('Retry'),
            ),
          ],
        );
      case DataUiStatus.empty:
        body = Text(
          'No status change has been recorded.',
          style: theme.textTheme.labelLarge?.copyWith(
            fontStyle: FontStyle.italic,
          ),
        );
      case DataUiStatus.loaded:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < provider.statusChanges.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              EmployeeStatusChangeTile(
                change: provider.statusChanges[i],
                statusLabels: labels,
              ),
            ],
            if (provider.hasMoreStatusChanges)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: provider.isLoadingMoreStatusChanges
                      ? null
                      : () => provider.loadStatusChanges(more: true),
                  icon: provider.isLoadingMoreStatusChanges
                      ? const SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more_rounded),
                  label: const Text('Show more'),
                ),
              ),
          ],
        );
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            const EmployeeSectionHeading(
              title: 'Status History',
              icon: Icons.swap_horiz_rounded,
            ),
            body,
          ],
        ),
      ),
    );
  }

  Widget _personalCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeePersonalInfo>(
        subsection: EmployeeSubsection.personal,
        provider: provider,
        employee: e,
        state: provider.personal,
        missingText: 'No personal information is on file.',
        builder: (p) => EmployeeFacts(
          children: [
            EmployeeFactRow(label: 'Gender', value: p.genderLabel),
            EmployeeFactRow(
              label: 'Date of Birth',
              value: p.dateOfBirth == null
                  ? null
                  : '${formatEmployeeDate(p.dateOfBirth)}'
                        '${p.age == null ? '' : ' (${p.age} years)'}',
            ),
            EmployeeFactRow(label: "Father's Name", value: p.fathersName),
            EmployeeFactRow(label: "Mother's Name", value: p.mothersName),
            EmployeeFactRow(label: 'Marital Status', value: p.maritalLabel),
            if (p.spouseName != null)
              EmployeeFactRow(label: "Spouse's Name", value: p.spouseName),
            EmployeeFactRow(label: 'Blood Group', value: p.bloodGroup),
            EmployeeFactRow(
              label: 'Religion',
              value: p.religionLabel ?? p.religion,
            ),
          ],
        ),
      );

  Widget _nationalityCard(
    EmployeeDetailsProvider provider,
    EmployeeDetail e,
  ) => _recordCard<EmployeeNationalityInfo>(
    subsection: EmployeeSubsection.nationality,
    provider: provider,
    employee: e,
    state: provider.nationality,
    missingText: 'No nationality or ID information is on file.',
    builder: (n) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EmployeeFacts(
          children: [
            EmployeeFactRow(
              label: 'Nationality',
              value: n.nationalityLabel.isEmpty
                  ? n.nationality
                  : n.nationalityLabel,
            ),
            EmployeeFactRow(label: 'National ID', value: n.nationalId),
            EmployeeFactRow(label: 'Passport Number', value: n.passportNumber),
            EmployeeFactRow(label: 'SSN', value: n.ssn),
            EmployeeFactRow(
              label: 'Birth Certificate Number',
              value: n.birthCertificateNumber,
            ),
          ],
        ),
        EmployeeDocumentRow(
          label: 'National ID Copy',
          document: n.nationalIdCopy,
        ),
        EmployeeDocumentRow(label: 'Passport Copy', document: n.passportCopy),
        EmployeeDocumentRow(label: 'Other Document', document: n.otherDocument),
      ],
    ),
  );

  Widget _contactCard(
    EmployeeDetailsProvider provider,
    EmployeeDetail e,
  ) => _recordCard<EmployeeContactInfo>(
    subsection: EmployeeSubsection.contact,
    provider: provider,
    employee: e,
    state: provider.contact,
    missingText: 'No contact information is on file.',
    builder: (c) => EmployeeFacts(
      children: [
        EmployeeFactRow(label: 'Personal Contact', value: c.personalContact),
        EmployeeFactRow(
          label: 'Alternative Contact',
          value: c.alternativeContact,
        ),
        EmployeeFactRow(label: 'Office Contact', value: c.officeContact),
        EmployeeFactRow(label: 'Personal Email', value: c.personalEmail),
        EmployeeFactRow(label: 'Office Email', value: c.officeEmail),
        EmployeeFactRow(label: 'Present Address', value: c.presentAddress),
        EmployeeFactRow(label: 'Permanent Address', value: c.permanentAddress),
      ],
    ),
  );

  Widget _emergencyCard(EmployeeDetailsProvider provider, EmployeeDetail e) {
    final state = provider.emergencyContacts;
    final contacts = state.data ?? const <EmployeeEmergencyContact>[];
    final canAdd =
        provider.hasCreatePermission &&
        !state.isLoading &&
        !state.hasFailed &&
        contacts.length < employeeMaxEmergencyContacts;
    return EmployeeSubsectionCard(
      subsection: EmployeeSubsection.emergency,
      recordId: null,
      holder: e.displayName,
      caption: state.isReady
          ? '${contacts.length}/$employeeMaxEmergencyContacts'
          : null,
      actions: [
        if (canAdd)
          IconButton(
            tooltip: 'Add Emergency Contact',
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            onPressed: () => _editContact(provider, contacts),
            icon: const Icon(Icons.add_rounded),
          ),
      ],
      child: EmployeeRecordBody<List<EmployeeEmergencyContact>>(
        state: state,
        subsection: EmployeeSubsection.emergency,
        missingText: 'No emergency contact is on file.',
        onRetry: () => provider.reloadRecord(EmployeeSubsection.emergency),
        builder: (contacts) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < contacts.length; i++) ...[
              if (i > 0) const Divider(height: 16),
              _EmergencyContactTile(
                contact: contacts[i],
                holder: e.displayName,
                canEdit: provider.hasUpdatePermission,
                canDelete: provider.hasDeletePermission,
                canViewHistory: provider.hasAuditViewPermission,
                onEdit: () => _editContact(provider, contacts, contacts[i]),
                onDelete: () => _removeContact(provider, contacts[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _educationCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeeEducationInfo>(
        subsection: EmployeeSubsection.education,
        provider: provider,
        employee: e,
        state: provider.education,
        missingText: 'No education information is on file.',
        builder: (edu) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EmployeeFacts(
              children: [
                EmployeeFactRow(
                  label: 'Highest Degree',
                  value: edu.degreeLabel,
                ),
                EmployeeFactRow(label: 'Institution', value: edu.institution),
              ],
            ),
            for (final slot in employeeCertificateSlots)
              if (edu.certificates[slot.field] != null)
                EmployeeDocumentRow(
                  label: slot.label,
                  document: edu.certificates[slot.field],
                ),
          ],
        ),
      );

  Widget _experienceCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeeExperienceInfo>(
        subsection: EmployeeSubsection.experience,
        provider: provider,
        employee: e,
        state: provider.experience,
        missingText: 'No previous experience is on file.',
        builder: (x) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EmployeeFacts(
              children: [
                EmployeeFactRow(label: 'Organization', value: x.organization),
                EmployeeFactRow(label: 'Designation', value: x.designation),
                EmployeeFactRow(
                  label: 'Joined',
                  value: formatEmployeeDate(x.joiningDate),
                ),
                EmployeeFactRow(
                  label: 'Left',
                  value: formatEmployeeDate(x.leavingDate),
                ),
                EmployeeFactRow(label: 'Duration', value: x.duration),
              ],
            ),
            if (x.certificate != null)
              EmployeeDocumentRow(
                label: 'Experience Certificate',
                document: x.certificate,
              ),
          ],
        ),
      );

  Widget _bankCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeeBankInfo>(
        subsection: EmployeeSubsection.bank,
        provider: provider,
        employee: e,
        state: provider.bank,
        missingText: 'No bank account is on file.',
        builder: (b) => EmployeeFacts(
          children: [
            EmployeeFactRow(label: 'Bank', value: b.bankName),
            EmployeeFactRow(label: 'Branch', value: b.branchName),
            EmployeeFactRow(label: 'Bank Address', value: b.bankAddress),
            EmployeeFactRow(label: 'Account Holder', value: b.accountHolder),
            EmployeeFactRow(label: 'Account Number', value: b.accountNumber),
            EmployeeFactRow(
              label: 'Account Type',
              value: b.accountTypeLabel.isEmpty
                  ? b.accountType
                  : b.accountTypeLabel,
            ),
          ],
        ),
      );

  Widget _salaryCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeeSalaryAssignment>(
        subsection: EmployeeSubsection.salary,
        provider: provider,
        employee: e,
        state: provider.salary,
        missingText: 'No salary structure is assigned.',
        builder: (s) {
          final amount = s.amount;
          final money = NumberFormat('#,##0.00');
          return EmployeeFacts(
            children: [
              EmployeeFactRow(label: 'Structure', value: s.structureName),
              EmployeeFactRow(label: 'Company', value: s.companyName),
              EmployeeFactRow(label: 'Grade', value: s.gradeName),
              EmployeeFactRow(
                label: 'Pay Basis',
                value: s.isHourly ? 'Hourly Rate' : 'Monthly Salary',
              ),
              EmployeeFactRow(
                label: s.isHourly ? 'Hourly Rate' : 'Base Salary',
                value: amount == null
                    ? null
                    : '${money.format(amount)}'
                          '${s.isOverridden ? ' (custom)' : ''}',
              ),
              EmployeeFactRow(
                label: 'Effective From',
                value: formatEmployeeDate(s.effectiveFrom),
              ),
              EmployeeFactRow(
                label: 'Effective To',
                value: s.effectiveTo == null
                    ? 'Open-ended'
                    : formatEmployeeDate(s.effectiveTo),
              ),
              EmployeeFactRow(
                label: 'Status',
                value: s.isActive ? 'Active' : 'Inactive',
              ),
              if (s.remarks != null)
                EmployeeFactRow(label: 'Remarks', value: s.remarks),
            ],
          );
        },
      );

  Widget _scheduleCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeeScheduleInfo>(
        subsection: EmployeeSubsection.schedule,
        provider: provider,
        employee: e,
        state: provider.schedule,
        missingText: 'No work schedule is assigned.',
        recordId: provider.schedule.data == null
            ? null
            : '${provider.schedule.data!.id}',
        builder: (s) => EmployeeFacts(
          children: [
            EmployeeFactRow(label: 'Work Shift', value: s.shiftName),
            EmployeeFactRow(
              label: 'Shift Time',
              value: s.flexibleHours ? 'Flexible hours' : s.timeRange,
            ),
            EmployeeFactRow(
              label: 'Break',
              value: s.breakMinutes == null ? null : '${s.breakMinutes} min',
            ),
            EmployeeFactRow(
              label: 'Grace Period',
              value: s.graceMinutes == null ? null : '${s.graceMinutes} min',
            ),
            EmployeeFactRow(
              label: 'Night Shift',
              value: s.nightShift ? 'Yes' : 'No',
            ),
            EmployeeFactRow(
              label: 'Effective From',
              value: formatEmployeeDate(s.effectiveFrom),
            ),
            EmployeeFactRow(
              label: 'Effective To',
              value: s.effectiveTo == null
                  ? 'Open-ended'
                  : formatEmployeeDate(s.effectiveTo),
            ),
            EmployeeFactRow(
              label: 'In Force',
              value: s.isCurrent ? 'Current schedule' : 'Not current',
            ),
          ],
        ),
      );

  Widget _medicalCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeeMedicalInfo>(
        subsection: EmployeeSubsection.medical,
        provider: provider,
        employee: e,
        state: provider.medical,
        missingText: 'No medical history is on file.',
        builder: (m) => EmployeeFacts(
          children: [
            EmployeeFactRow(label: 'Blood Group', value: m.bloodGroup),
            EmployeeFactRow(
              label: 'Conditions',
              value: m.conditions.isEmpty
                  ? 'None reported'
                  : m.conditions.join(', '),
            ),
            EmployeeFactRow(label: 'Allergy', value: m.allergy ?? 'None'),
          ],
        ),
      );

  Widget _policeCard(EmployeeDetailsProvider provider, EmployeeDetail e) =>
      _recordCard<EmployeePoliceCaseInfo>(
        subsection: EmployeeSubsection.police,
        provider: provider,
        employee: e,
        state: provider.police,
        missingText: 'No police case record is on file.',
        builder: (p) => EmployeeFacts(
          children: [
            EmployeeFactRow(
              label: 'Police Case',
              value: p.hasCase ? 'Yes' : 'No',
            ),
            if (p.hasCase)
              EmployeeFactRow(label: 'Description', value: p.description),
          ],
        ),
      );
}

/// One section's page: pulls to refresh and leaves room under the last card for
/// the button.
class _SectionPage extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final List<Widget> children;

  const _SectionPage({
    super.key,
    required this.onRefresh,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 6, bottom: 96),
        children: children,
      ),
    );
  }
}

enum _ContactAction { edit, delete, history }

/// One emergency contact with a menu of what may be done to it: change it,
/// remove it, read its history.
class _EmergencyContactTile extends StatelessWidget {
  final EmployeeEmergencyContact contact;
  final String holder;
  final bool canEdit;
  final bool canDelete;
  final bool canViewHistory;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EmergencyContactTile({
    required this.contact,
    required this.holder,
    required this.canEdit,
    required this.canDelete,
    required this.canViewHistory,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasMenu = canEdit || canDelete || canViewHistory;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                contact.name,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                contact.relationshipLabel.isEmpty
                    ? contact.relationship
                    : contact.relationshipLabel,
                style: textTheme.labelLarge,
              ),
              Text(contact.number, style: textTheme.bodySmall),
              if (contact.address != null)
                Text(contact.address!, style: textTheme.labelLarge),
            ],
          ),
        ),
        if (hasMenu)
          PopupMenuButton<_ContactAction>(
            tooltip: 'Emergency contact options',
            padding: EdgeInsets.zero,
            iconSize: 20,
            position: PopupMenuPosition.under,
            onSelected: (action) {
              switch (action) {
                case _ContactAction.edit:
                  onEdit();
                case _ContactAction.delete:
                  onDelete();
                case _ContactAction.history:
                  showEmployeeRecordHistory(
                    context,
                    subsection: EmployeeSubsection.emergency,
                    recordId: '${contact.id}',
                    holder: '$holder · ${contact.name}',
                  );
              }
            },
            itemBuilder: (context) => [
              if (canEdit)
                const PopupMenuItem(
                  value: _ContactAction.edit,
                  child: EmployeeMenuRow(
                    icon: Icons.edit_outlined,
                    label: 'Edit',
                  ),
                ),
              if (canViewHistory)
                const PopupMenuItem(
                  value: _ContactAction.history,
                  child: EmployeeMenuRow(
                    icon: Icons.history_rounded,
                    label: 'History',
                  ),
                ),
              if (canDelete)
                const PopupMenuItem(
                  value: _ContactAction.delete,
                  child: EmployeeMenuRow(
                    icon: Icons.delete_outline_rounded,
                    label: 'Remove',
                    color: AppTheme.dangerColor,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
