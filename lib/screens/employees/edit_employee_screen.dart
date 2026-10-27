import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/employee/add_employee_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/add_employee_provider.dart';
import '../../providers/employeeProviders/edit_employee_provider.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'utils/add_employee_fields.dart';
import 'utils/add_employee_optional_steps.dart';
import 'utils/add_employee_required_steps.dart';
import 'utils/employee_step_widgets.dart';
import 'utils/employee_widgets.dart';

/// What opens the Edit Employee page.
class EmployeeEditArgs {
  final String employeeId;

  /// The step the form opens on.
  final AddEmployeeStep step;

  const EmployeeEditArgs({
    required this.employeeId,
    this.step = AddEmployeeStep.basic,
  });
}

/// Edit Employee: the Add Employee form over an employee that exists. The same
/// eleven steps, filled in from the employee's records, but each one is saved on
/// its own (Save), so a change to the bank details does not wait on, or put at
/// risk, the rest. A step shows when it has unsaved changes; leaving with any
/// asks first. The page closes with `true` when anything was saved, so the
/// employee's page behind it reads again.
class EditEmployeeScreen extends StatefulWidget {
  final EmployeeEditArgs args;

  const EditEmployeeScreen({super.key, required this.args});

  @override
  State<EditEmployeeScreen> createState() => _EditEmployeeScreenState();
}

class _EditEmployeeScreenState extends State<EditEmployeeScreen> {
  static const double _formMaxWidth = 720;

  final _scrollController = ScrollController();
  final Map<AddEmployeeStep, GlobalKey> _chipKeys = {
    for (final step in AddEmployeeStep.values) step: GlobalKey(),
  };

  AddEmployeeStep? _shownStep;
  bool _savedAny = false;

  EditEmployeeProvider get _provider => context.read<EditEmployeeProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = _provider;
    provider.resetDataAndState();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    // Only those who may update see the form; nobody else needs the records.
    if (!mounted ||
        !provider.hasViewPermission ||
        !provider.hasUpdatePermission) {
      return;
    }
    await provider.loadEmployee(widget.args.employeeId);
    if (!mounted) return;
    provider.goToStep(widget.args.step);
  }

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

  Future<void> _save(EditEmployeeProvider provider) async {
    final step = provider.step;
    var result = await provider.saveStep(step);
    if (!mounted) return;
    if (result == EmployeeStepSave.wantsRemoval) {
      final remove = await confirmEmployeeAction(
        context,
        title: 'Remove ${step.label}?',
        message:
            'Every field of ${step.label} is empty. Saving removes the '
            'record from this employee.',
        confirmLabel: 'Remove',
        confirmIcon: Icons.delete_rounded,
        icon: Icons.warning_amber_rounded,
        isIrreversible: true,
      );
      if (!remove || !mounted) return;
      if (await provider.removeStep(step)) _savedAny = true;
      return;
    }
    if (result == EmployeeStepSave.saved) _savedAny = true;
  }

  Future<void> _leave() async {
    final provider = _provider;
    if (provider.hasUnsavedChanges) {
      final leave = await confirmEmployeeAction(
        context,
        title: 'Discard unsaved changes?',
        message:
            '${provider.unsavedStepCount} '
            '${provider.unsavedStepCount == 1 ? 'step has' : 'steps have'} '
            'changes that were not saved.',
        confirmLabel: 'Discard',
        icon: Icons.warning_amber_rounded,
        confirmIcon: Icons.delete_sweep_rounded,
      );
      if (!leave || !mounted) return;
    }
    if (mounted) Navigator.pop(context, _savedAny);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EditEmployeeProvider>();
    final ready =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission &&
        provider.loadStatus == DataUiStatus.loaded;
    if (ready) _followStep(provider.step);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: ready
            ? _EditBottomBar(onSave: () => _save(provider))
            : null,
        body: CustomScrollView(
          controller: _scrollController,
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                onPressed: _leave,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: 'Edit Employee',
              subtitle: provider.employeeName.isEmpty
                  ? null
                  : '${provider.employeeName} · ${widget.args.employeeId}',
              appBarBottomWidget: ready
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(kToolbarHeight + 4),
                      child: EmployeeStepStrip(
                        selected: provider.step,
                        stateOf: provider.stateOf,
                        onSelect: provider.goToStep,
                        keys: _chipKeys,
                      ),
                    )
                  : null,
            ),
            ..._buildBody(provider, ready),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(EditEmployeeProvider provider, bool ready) {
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
              PermissionFeature.employee,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (!provider.hasUpdatePermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.employee,
              PermissionAction.update,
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
            message: provider.loadError ?? 'Failed to load the employee',
            onRetry: _load,
          ),
        ];
      case DataUiStatus.empty:
      case DataUiStatus.loaded:
        break;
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
                  if (!provider.exists(provider.step))
                    EmployeeNote(
                      icon: Icons.info_outline_rounded,
                      color: Colors.orange,
                      text: provider.step.isRequired
                          ? 'This employee has no ${provider.step.label} '
                                'record yet. Fill it in and save to add it.'
                          : 'This employee has no ${provider.step.label} '
                                'record. Fill it in and save to add it.',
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

/// Above: whether the step has unsaved changes (with Discard to drop them).
/// Below: Back and Next either side of Save, which takes the rest of the width.
class _EditBottomBar extends StatelessWidget {
  final VoidCallback onSave;

  const _EditBottomBar({required this.onSave});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<EditEmployeeProvider>();
    final step = provider.step;
    final modified = provider.isModified(step);
    final saving = provider.isSaving;

    final String status;
    final Color? statusColor;
    if (provider.unsavedStepCount == 0) {
      status = 'All changes saved';
      statusColor = Colors.green.shade700;
    } else if (modified) {
      status = 'Unsaved changes in ${step.label}';
      statusColor = Colors.blue.shade700;
    } else {
      final others = provider.unsavedStepCount;
      status =
          '$others other ${others == 1 ? 'step has' : 'steps have'} '
          'unsaved changes';
      statusColor = Colors.blue.shade700;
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
              maxWidth: _EditEmployeeScreenState._formMaxWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  SizedBox(
                    height: 32,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            status,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: statusColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (modified)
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
                            onPressed: saving
                                ? null
                                : () => provider.discardStep(step),
                            child: const Text('Discard'),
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
                        onPressed: provider.isFirstStep || saving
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
                          onPressed: modified && !saving ? onSave : null,
                          icon: saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_rounded),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              saving
                                  ? 'Saving…'
                                  : provider.exists(step)
                                  ? 'Save Changes'
                                  : 'Add ${step.label}',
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
                          onPressed: saving ? null : provider.goNext,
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
