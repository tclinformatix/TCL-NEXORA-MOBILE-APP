import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/timeline_entry.dart';

class LeavePolicyApprovalWorkflow extends StatefulWidget {
  final bool lineManagerEnabled;
  final bool departmentLeadEnabled;
  final bool skipLineManagerIfSignatory;
  final bool skipDepartmentLeadIfSignatory;
  final ValueChanged<bool>? onLineManagerChanged;
  final ValueChanged<bool>? onDepartmentLeadChanged;
  final ValueChanged<bool>? onSkipLineManagerChanged;
  final ValueChanged<bool>? onSkipDepartmentLeadChanged;
  final bool initiallyExpanded;

  const LeavePolicyApprovalWorkflow({
    super.key,
    required this.lineManagerEnabled,
    required this.departmentLeadEnabled,
    required this.skipLineManagerIfSignatory,
    required this.skipDepartmentLeadIfSignatory,
    this.onLineManagerChanged,
    this.onDepartmentLeadChanged,
    this.onSkipLineManagerChanged,
    this.onSkipDepartmentLeadChanged,
    this.initiallyExpanded = true,
  });

  bool get editable =>
      onLineManagerChanged != null || onDepartmentLeadChanged != null;

  @override
  State<LeavePolicyApprovalWorkflow> createState() =>
      _LeavePolicyApprovalWorkflowState();
}

class _LeavePolicyApprovalWorkflowState
    extends State<LeavePolicyApprovalWorkflow> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).dividerColor.withAlpha(90);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: border),
                      ),
                      child: const Icon(Icons.verified_user_outlined, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Approval Workflow Configuration',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Configure the approval hierarchy and skip conditions',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                    if (constraints.maxWidth >= 430) ...[
                      const SizedBox(width: 8),
                      GenericChip(
                        label: 'Multi-Level Hierarchy',
                        color: AppTheme.secondaryColor,
                        fontSize: Theme.of(
                          context,
                        ).textTheme.labelSmall?.fontSize,
                      ),
                    ],
                    const SizedBox(width: 6),
                    Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 180),
            crossFadeState: _expanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _workflowEntry(
                    context,
                    number: 1,
                    icon: Icons.supervisor_account_outlined,
                    title: 'Line Manager Approval',
                    subtitle:
                        'First-level review before reaching higher authorities',
                    enabled: widget.lineManagerEnabled,
                    onEnabledChanged: widget.onLineManagerChanged,
                    skipTitle: 'Skip if Line Manager is also a Signatory',
                    skipSubtitle:
                        'Avoid a duplicate review when already in the signatory list',
                    skipEnabled: widget.skipLineManagerIfSignatory,
                    onSkipChanged: widget.onSkipLineManagerChanged,
                  ),
                  _workflowEntry(
                    context,
                    number: 2,
                    icon: Icons.apartment_rounded,
                    title: 'Department Lead Approval',
                    subtitle: 'Departmental review before final sanction',
                    enabled: widget.departmentLeadEnabled,
                    onEnabledChanged: widget.onDepartmentLeadChanged,
                    skipTitle: 'Skip if Department Lead is also a Signatory',
                    skipSubtitle:
                        'Avoid a duplicate review when already in the signatory list',
                    skipEnabled: widget.skipDepartmentLeadIfSignatory,
                    onSkipChanged: widget.onSkipDepartmentLeadChanged,
                  ),
                  TimelineEntry(
                    nodeSize: 30,
                    connectorThickness: 2,
                    isLastEntry: true,
                    isExpansible: false,
                    backgroundColor: Theme.of(context).cardTheme.color,
                    color: AppTheme.secondaryColor,
                    nodeChild: const Text(
                      '3',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    title: _stageCard(
                      context,
                      icon: Icons.approval_outlined,
                      title: 'Signatories Final Sanction',
                      subtitle:
                          'Final approval by designated company signatories',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_outline_rounded, size: 16),
                          const SizedBox(width: 5),
                          Text(
                            'Always Enforced',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ],
                      ),
                      badge: 'MANDATORY',
                    ),
                  ),
                  const SizedBox(height: 8),
                  _flowPreview(context),
                ],
              ),
            ),
            secondChild: const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _workflowEntry(
    BuildContext context, {
    required int number,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool enabled,
    required ValueChanged<bool>? onEnabledChanged,
    required String skipTitle,
    required String skipSubtitle,
    required bool skipEnabled,
    required ValueChanged<bool>? onSkipChanged,
  }) {
    return TimelineEntry(
      nodeSize: 30,
      connectorThickness: 2,
      isExpansible: false,
      backgroundColor: Theme.of(context).cardTheme.color,
      color: enabled ? AppTheme.primaryColor : Colors.blueGrey,
      nodeChild: Text(
        '$number',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      title: _stageCard(
        context,
        icon: icon,
        title: title,
        subtitle: subtitle,
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  enabled ? 'Included in Flow' : 'Disabled',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const SizedBox(width: 6),

              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 80, maxHeight: 35),
                child: FittedBox(
                  child: Switch(
                    value: enabled,
                    onChanged: onEnabledChanged
                  ),
                ),
              ),
            ],
          ),
        ),
        content: SizedBox(
          width: double.infinity,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: enabled
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _skipCard(
                    context,
                    title: skipTitle,
                    subtitle: skipSubtitle,
                    value: skipEnabled,
                    onChanged: onSkipChanged,
                  ),
                )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  Widget _stageCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
    Widget? content,
    String? badge,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withAlpha(40),
        borderRadius: BorderRadius.circular(10),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final description = Row(
            children: [
              Icon(
                icon,
                size: Theme.of(context).textTheme.titleMedium?.fontSize,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        if (badge != null)
                          GenericChip(
                            label: badge,
                            color: Colors.blueGrey,
                            fontSize: 9,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (constraints.maxWidth >= 560)...[
                Row(
                  children: [
                    Expanded(child: description),
                    const SizedBox(width: 12),
                    trailing,
                  ],
                )
              ]
              else...[
                description,
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: trailing),
              ],

              if (content != null) content,
            ],
          );
        },
      ),
    );
  }

  Widget _skipCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Theme.of(context).dividerColor.withAlpha(100)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final description = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          );
          final control = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: value,
                visualDensity: VisualDensity.compact,
                onChanged: onChanged == null
                    ? null
                    : (next) => onChanged(next ?? false),
              ),
              Text(
                value ? 'Skip Enabled' : 'Do Not Skip',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          );
          if (constraints.maxWidth >= 520) {
            return Row(
              children: [
                Expanded(child: description),
                control,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              description,
              control,
            ],
          );
        },
      ),
    );
  }

  Widget _flowPreview(BuildContext context) {
    final steps = <({IconData icon, String label, bool? skipEnabled})>[
      (icon: Icons.person_rounded, label: 'Employee Request', skipEnabled: false),
      if (widget.lineManagerEnabled)
        (icon: Icons.supervisor_account_rounded, label: 'Line Manager', skipEnabled: widget.skipLineManagerIfSignatory),
      if (widget.departmentLeadEnabled)
        (icon: Icons.apartment_rounded, label: 'Department Lead', skipEnabled: widget.skipDepartmentLeadIfSignatory),
      (icon: Icons.approval_rounded, label: 'Signatories', skipEnabled: false),
      (icon: Icons.check_circle_rounded, label: 'Approved', skipEnabled: false),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Row(
                children: [
                  const Icon(Icons.insights_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Live Approval Flow Hierarchy',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              );
              final routing = Text(
                'Sequential Routing',
                style: Theme.of(context).textTheme.labelMedium,
              );
              if (constraints.maxWidth >= 430) {
                return Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 12),
                    routing,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, const SizedBox(height: 4), routing],
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 4,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var index = 0; index < steps.length; index++) ...[
                // Chip(
                //   avatar: Icon(steps[index].icon, size: 15),
                //   label: Text(steps[index].label),
                //   padding: EdgeInsets.symmetric(vertical: 4),
                //   labelPadding: const EdgeInsets.only(right: 8),
                //   visualDensity: VisualDensity.compact,
                // ),

                _flowItem(steps[index].icon, steps[index].label, steps[index].skipEnabled ?? false),
                if (index < steps.length - 1)
                  const Icon(Icons.chevron_right_rounded, size: 18),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _flowItem(IconData icon, String label, bool skipEnabled) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Theme.of(context).dividerColor.withAlpha(80)),
        color: Colors.blueGrey.withAlpha(40)
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(icon, size: 15),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          if (skipEnabled)...[
            Container(
              margin: const EdgeInsets.only(left: 4),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppTheme.secondaryColor.withAlpha(160)),
                color: AppTheme.secondaryColor.withAlpha(40)
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(
                    'Skip',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold
                    )
                  ),
                  Icon(
                    Icons.bolt_rounded,
                    color: Colors.amber,
                    size: Theme.of(context).textTheme.labelLarge?.fontSize
                  ),
                ],
              ),
            )
          ],
        ],
      ),
    );
  }
}
