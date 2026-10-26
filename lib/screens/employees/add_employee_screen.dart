import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/employee/add_employee_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/add_employee_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/add_employee_optional_steps.dart';
import 'utils/add_employee_required_steps.dart';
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
    final another = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EmployeeCreatedDialog(result: result),
    );
    if (!mounted) return;
    if (another == true) {
      provider.startAnother();
      return;
    }
    await Navigator.pushReplacementNamed(
      context,
      AppRoutes.employeesEmployeeList,
    );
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
                    child: _StepStrip(provider: provider, keys: _chipKeys),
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
                  _StepHeader(step: provider.step, index: provider.stepIndex),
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

// ── Step strip ──────────────────────────────────────────────────────────────

/// The steps as chips, each showing how it stands, with the overall progress
/// under them.
class _StepStrip extends StatelessWidget {
  final AddEmployeeProvider provider;
  final Map<AddEmployeeStep, GlobalKey> keys;

  const _StepStrip({required this.provider, required this.keys});

  @override
  Widget build(BuildContext context) {
    final progress = provider.requiredStepCount == 0
        ? 0.0
        : provider.completedRequiredSteps / provider.requiredStepCount;
    return Column(
      children: [
        SizedBox(
          height: kToolbarHeight,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              spacing: 8,
              children: [
                for (final step in AddEmployeeStep.values)
                  _StepChip(
                    key: keys[step],
                    step: step,
                    index: AddEmployeeStep.values.indexOf(step),
                    state: provider.stateOf(step),
                    selected: provider.step == step,
                    onTap: () => provider.goToStep(step),
                  ),
              ],
            ),
          ),
        ),
        LinearProgressIndicator(value: progress, minHeight: 4),
      ],
    );
  }
}

class _StepChip extends StatelessWidget {
  final AddEmployeeStep step;
  final int index;
  final AddEmployeeStepState state;
  final bool selected;
  final VoidCallback onTap;

  const _StepChip({
    super.key,
    required this.step,
    required this.index,
    required this.state,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (IconData icon, Color color) = switch (state) {
      AddEmployeeStepState.complete => (
        Icons.check_circle_rounded,
        Colors.green.shade600,
      ),
      AddEmployeeStepState.incomplete => (
        step.isRequired
            ? Icons.radio_button_unchecked_rounded
            : Icons.error_outline_rounded,
        step.isRequired ? Colors.orange : AppTheme.dangerColor,
      ),
      AddEmployeeStepState.empty => (
        Icons.remove_circle_outline_rounded,
        theme.hintColor,
      ),
    };
    final primary = theme.colorScheme.primary;
    return Tooltip(
      message: step.description,
      child: Material(
        color: selected ? primary.withAlpha(35) : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? primary : theme.dividerColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Icon(icon, size: 16, color: color),
                Text(
                  '${index + 1}. ${step.label}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: selected ? FontWeight.bold : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The title of the step on show.
class _StepHeader extends StatelessWidget {
  final AddEmployeeStep step;
  final int index;

  const _StepHeader({required this.step, required this.index});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: 12,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppTheme.primaryColor,
          child: Text(
            '${index + 1}',
            style: textTheme.bodySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                step.label,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(step.description, style: textTheme.labelLarge),
            ],
          ),
        ),
        if (!step.isRequired)
          GenericChip(
            label: 'Optional',
            color: Colors.blueGrey,
            fontSize: textTheme.labelLarge?.fontSize,
          ),
      ],
    );
  }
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
      progressColor = provider.canCreate ? Colors.green.shade700 : null;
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
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  // Tall enough for Skip, so the bar does not change height
                  // between a required step and an optional one.
                  SizedBox(
                    height: 32,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            progress,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: progressColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!step.isRequired)
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: compact,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                            onPressed: submitting ? null : provider.skipStep,
                            child: const Text('Skip'),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: compact,
                          padding: sidePadding,
                        ),
                        onPressed: provider.isFirstStep || submitting
                            ? null
                            : provider.goBack,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Back'),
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
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: compact,
                            padding: sidePadding,
                          ),
                          onPressed: submitting ? null : provider.goNext,
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                          iconAlignment: IconAlignment.end,
                          label: const Text('Next'),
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
        color: Colors.green.shade600,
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
                style: textTheme.labelLarge?.copyWith(color: Colors.orange),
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
