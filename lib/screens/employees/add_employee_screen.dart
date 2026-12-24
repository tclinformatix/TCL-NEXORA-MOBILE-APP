import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../theme/app_status_colors.dart';
import '../../models/employee/add_employee_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/add_employee_provider.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/add_employee_optional_steps.dart';
import 'utils/add_employee_required_steps.dart';
import 'utils/employee_step_widgets.dart';
import 'utils/employee_widgets.dart';

/// Add Employee: the web's eleven-step form. Seven steps are required (basic
/// information, personal, contact, education, nationality, salary structure and
/// work schedule); experience, bank, medical history and police case can be
/// skipped. The strip at the top shows where each step stands and moves between
/// them; Create Employee unlocks once every required step is in order, whichever
/// step the user is on. Nothing is saved until then — the employee is created in
/// one call, so a refusal leaves the form as it was and points at the step the
/// backend names.
class AddEmployeeScreen extends StatefulWidget {
  const AddEmployeeScreen({super.key});

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  static const double _formMaxWidth = 720;

  final _scrollController = ScrollController();
  final Map<AddEmployeeStep, GlobalKey> _chipKeys = {
    for (final step in AddEmployeeStep.values) step: GlobalKey(),
  };

  AddEmployeeStep? _shownStep;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<AddEmployeeProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.load();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// A new step opens at its top, with its chip in view.
  void _followStep(AddEmployeeStep step) {
    if (_shownStep == step) return;
    _shownStep = step;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      final chip = _chipKeys[step]?.currentContext;
      if (chip != null) {
        Scrollable.ensureVisible(
          chip,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  Future<void> _submit(AddEmployeeProvider provider) async {
    final result = await provider.submit();
    if (result == null || !mounted) return;
    final another = await showAppDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EmployeeCreatedDialog(result: result),
    );
    if (!mounted) return;
    if (another == true) {
      provider.startAnother();
      return;
    }
    // The finished form is not a place back should return to.
    AppNavigation.replaceCurrent(AppRoutes.employeesEmployeeList);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AddEmployeeProvider>();
    final ready =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission &&
        provider.loadStatus == DataUiStatus.loaded &&
        provider.companies.isNotEmpty;
    if (ready) _followStep(provider.step);

    return AppShell(
      currentRoute: AppRoutes.employeesAddEmployee,
      bottomNavBar: ready
          ? _BottomBar(onCreate: () => _submit(provider))
          : null,
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            title: 'Add Employee',
            subtitle: ready
                ? '${provider.completedRequiredSteps} of '
                      '${provider.requiredStepCount} required steps done'
                : null,
            appBarBottomWidget: ready
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 4),
                    child: EmployeeStepStrip(
                      selected: provider.step,
                      stateOf: provider.stateOf,
                      onSelect: provider.goToStep,
                      keys: _chipKeys,
                      progress: provider.requiredStepCount == 0
                          ? 0
                          : provider.completedRequiredSteps /
                                provider.requiredStepCount,
                    ),
                  )
                : null,
          ),
          ..._buildBody(provider, ready),
        ],
      ),
    );
  }

  List<Widget> _buildBody(AddEmployeeProvider provider, bool ready) {
    const skeleton = [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 72),
      ),
    ];
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.addEmployee,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    switch (provider.loadStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return skeleton;
      case DataUiStatus.error:
        return [
          EmployeeMessageSliver(
            message: provider.loadError ?? 'Failed to load the form',
            onRetry: () => provider.load(force: true),
          ),
        ];
      case DataUiStatus.empty:
      case DataUiStatus.loaded:
        break;
    }
    if (!ready) {
      return const [
        EmployeeMessageSliver(
          message:
              'No company is available for your account, so an employee '
              'cannot be added.',
        ),
      ];
    }

    return [
      SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _formMaxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 20,
                children: [
                  EmployeeStepHeader(
                    step: provider.step,
                    index: provider.stepIndex,
                  ),
                  KeyedSubtree(
                    key: ValueKey(provider.step),
                    child: _stepBody(provider),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _stepBody(AddEmployeeProvider provider) => switch (provider.step) {
    AddEmployeeStep.basic => BasicStep(provider: provider),
    AddEmployeeStep.personal => PersonalStep(provider: provider),
    AddEmployeeStep.contact => ContactStep(provider: provider),
    AddEmployeeStep.education => EducationStep(provider: provider),
    AddEmployeeStep.nationality => NationalityStep(provider: provider),
    AddEmployeeStep.salary => SalaryStep(provider: provider),
    AddEmployeeStep.schedule => ScheduleStep(provider: provider),
    AddEmployeeStep.experience => ExperienceStep(provider: provider),
    AddEmployeeStep.bank => BankStep(provider: provider),
    AddEmployeeStep.medical => MedicalStep(provider: provider),
    AddEmployeeStep.police => PoliceStep(provider: provider),
  };
}

// ── Bottom bar ──────────────────────────────────────────────────────────────

/// Above: how many required steps are done (or why Create is off), with Skip on
/// the right for an optional step. Below: Back and Next either side of Create
/// Employee, which takes the rest of the width.
class _BottomBar extends StatelessWidget {
  final VoidCallback onCreate;

  const _BottomBar({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<AddEmployeeProvider>();
    final submitting = provider.isSubmitting;
    final step = provider.step;

    final String progress;
    final Color? progressColor;
    if (!provider.hasCreatePermission) {
      progress = 'You cannot create employees';
      progressColor = theme.colorScheme.error;
    } else {
      progress =
          '${provider.completedRequiredSteps}/'
          '${provider.requiredStepCount} required steps done';
      progressColor = provider.canCreate
          ? context.statusColors.text(StatusTone.success)
          : null;
    }

    const compact = VisualDensity.compact;
    const sidePadding = EdgeInsets.symmetric(horizontal: 12);

    return Material(
      elevation: 12,
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: _AddEmployeeScreenState._formMaxWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            progress,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: progressColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (!step.isRequired)
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.comfortable,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          onPressed: submitting ? null : provider.skipStep,
                          child: const Text('Skip'),
                        ),
                    ],
                  ),
                  Row(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: compact,
                          padding: sidePadding,
                        ),
                        onPressed: provider.isFirstStep || submitting
                            ? null
                            : provider.goBack,
                        child: const Text('Back'),
                      ),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            visualDensity: compact,
                            padding: sidePadding,
                          ),
                          onPressed: provider.canCreate && !submitting
                              ? onCreate
                              : null,
                          icon: submitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.person_add_alt_rounded),
                          // Shrinks on a narrow phone rather than cutting the
                          // label, as Back and Next keep their width.
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              submitting ? 'Creating…' : 'Create Employee',
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                      if (!provider.isLastStep)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            visualDensity: compact,
                            padding: sidePadding,
                          ),
                          onPressed: submitting ? null : provider.goNext,

                          child: const Text('Next'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Success ─────────────────────────────────────────────────────────────────

/// What follows a create: who was added, any emergency contact that could not
/// be, and the way on — another employee, or back to the list.
class _EmployeeCreatedDialog extends StatelessWidget {
  final AddEmployeeResult result;

  const _EmployeeCreatedDialog({required this.result});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      icon: Icon(
        Icons.check_circle_rounded,
        size: 48,
        color: context.statusColors.readableGraphic(
          AppStatusColors.base(StatusTone.success),
        ),
      ),
      title: const Text('Employee Created'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: result.name.isEmpty ? result.employeeId : result.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (result.name.isNotEmpty)
                    TextSpan(text: ' (${result.employeeId})'),
                  const TextSpan(text: ' has been added.'),
                ],
              ),
              style: textTheme.bodySmall,
            ),
            if (result.failedContacts.isNotEmpty) ...[
              Text(
                'These emergency contacts could not be added — add them from '
                'the employee\'s record:',
                style: textTheme.labelLarge?.copyWith(
                  color: context.statusColors.text(StatusTone.warning),
                ),
              ),
              for (final failure in result.failedContacts)
                Text('• $failure', style: textTheme.labelLarge),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Employee List'),
        ),
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.person_add_alt_rounded),
          label: const Text('Add Another'),
        ),
      ],
    );
  }
}
