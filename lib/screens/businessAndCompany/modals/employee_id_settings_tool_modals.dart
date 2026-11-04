import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/businessCompany/employee_id_settings_models.dart';
import '../../../providers/businessCompanyProviders/employee_id_tools_provider.dart';
import '../../../repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../utils/employee_id_settings_utils.dart';
import '../utils/employee_id_tools_widgets.dart';

/// Which of the two ID tools a [EmployeeIdSandboxModal] offers.
enum EmployeeIdSandboxMode { preview, generate }

/// The settings the tools run against, as a banner: the company with its
/// prefix, and the template.
class _SettingsContext extends StatelessWidget {
  final EmployeeIdSettingsListItem setting;

  const _SettingsContext({required this.setting});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            setting.companyName.isEmpty
                ? 'Employee ID settings'
                : setting.companyName,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodyMedium?.color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (setting.companyPrefix.isNotEmpty)
                TitleValueText(
                  title: 'Prefix:',
                  value: setting.companyPrefix,
                  valueStyle: employeeIdTextStyle(
                    context,
                    base: theme.textTheme.labelLarge,
                  ),
                  style: theme.textTheme.labelLarge,
                ),
              Text(
                setting.idFormat,
                style: employeeIdTextStyle(
                  context,
                  base: theme.textTheme.labelLarge,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

EmployeeIdToolsProvider _createTools(
  BuildContext context,
  EmployeeIdSettingsListItem setting,
) => EmployeeIdToolsProvider(
  repository: context.read<EmployeeIdSettingsRepository>(),
  settingId: setting.id,
  companyId: setting.companyId,
  startingNumber: setting.startingNumber,
);

// ── Preview / generate ──────────────────────────────────────────────────────

/// Previews or generates an ID for the settings, from a list card's menu (the
/// details page embeds the same [EmployeeIdSandboxPanel] with both tools).
///
/// The sheet owns an [EmployeeIdToolsProvider], created when it opens and
/// disposed when it closes, so it works from the list and from the details page.
class EmployeeIdSandboxModal extends StatelessWidget {
  final EmployeeIdSettingsListItem setting;
  final EmployeeIdSandboxMode mode;

  const EmployeeIdSandboxModal({
    super.key,
    required this.setting,
    required this.mode,
  });

  bool get _isPreview => mode == EmployeeIdSandboxMode.preview;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => _createTools(context, setting)..loadOptions(),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.of(context).viewInsets.bottom + 8,
          ),
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _isPreview
                    ? Icons.visibility_outlined
                    : Icons.auto_fix_high_rounded,
                title: _isPreview
                    ? 'Test Employee ID Preview'
                    : 'Generate Employee ID',
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    _SettingsContext(setting: setting),
                    const SizedBox(height: 16),
                    EmployeeIdSandboxPanel(
                      showPreview: _isPreview,
                      showGenerate: !_isPreview,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Analysis ────────────────────────────────────────────────────────────────

/// How the company's existing employee IDs are spread over its location /
/// department combinations: the highest number each prefix has reached and the
/// number the next ID would take, plus a deep dive into one combination.
class EmployeeIdAnalysisModal extends StatelessWidget {
  final EmployeeIdSettingsListItem setting;

  const EmployeeIdAnalysisModal({super.key, required this.setting});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => _createTools(context, setting)
        ..loadAnalysis()
        ..loadOptions(),
      child: _AnalysisBody(setting: setting),
    );
  }
}

class _AnalysisBody extends StatefulWidget {
  final EmployeeIdSettingsListItem setting;

  const _AnalysisBody({required this.setting});

  @override
  State<_AnalysisBody> createState() => _AnalysisBodyState();
}

class _AnalysisBodyState extends State<_AnalysisBody> {
  final _filter = TextEditingController();

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  List<EmployeeIdCombinationStat> _filtered(
    List<EmployeeIdCombinationStat> all,
  ) {
    final query = _filter.text.trim().toLowerCase();
    if (query.isEmpty) return all;
    return all
        .where(
          (c) =>
              c.location.toLowerCase().contains(query) ||
              c.department.toLowerCase().contains(query) ||
              c.expectedPrefix.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final tools = context.watch<EmployeeIdToolsProvider>();
    final analysis = tools.analysis;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.insights_rounded,
              title: 'Employee ID Sequence Analysis',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(top: 16),
              sliver: SliverToBoxAdapter(
                child: _SettingsContext(setting: widget.setting),
              ),
            ),
            if (tools.analysisStatus == DataUiStatus.initial ||
                tools.analysisStatus == DataUiStatus.loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (tools.analysisStatus == DataUiStatus.error)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedErrorCard(
                        icon: Icons.error_outline_rounded,
                        message:
                            tools.analysisError ??
                            'Failed to analyze the employee IDs',
                        isExpanded: true,
                      ),
                      TextButton.icon(
                        key: const ValueKey('employee-id-analysis-retry'),
                        onPressed: tools.loadAnalysis,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            else if (analysis != null) ...[
              SliverToBoxAdapter(child: _summary(context, analysis)),
              ..._combinations(context, analysis),
            ],
            SliverToBoxAdapter(child: _deepDive(context, tools)),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],
        ),
      ),
    );
  }

  Widget _summary(BuildContext context, EmployeeIdAnalysisResult analysis) {
    Widget tile(String label, String value, IconData icon, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: ShapeDecoration(
            color: color.withAlpha(30),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Icon(icon, size: 18, color: color),
              Text(
                value,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(label, style: Theme.of(context).textTheme.labelMedium),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        key: const ValueKey('employee-id-analysis-summary'),
        spacing: 8,
        children: [
          tile(
            'Combinations',
            '${analysis.combinations.length}',
            Icons.account_tree_outlined,
            Colors.blue,
          ),
          tile(
            'Matching IDs',
            '${analysis.totalMatching}',
            Icons.groups_2_outlined,
            Colors.green,
          ),
          tile(
            'Highest number',
            '#${analysis.highestNumber}',
            Icons.trending_up_rounded,
            Colors.orange,
          ),
        ],
      ),
    );
  }

  List<Widget> _combinations(
    BuildContext context,
    EmployeeIdAnalysisResult analysis,
  ) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final rows = _filtered(analysis.combinations);

    return [
      SliverPadding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                'Branch & Department Prefix Combinations',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.textTheme.bodyMedium?.color,
                  fontWeight: FontWeight.bold,
                ),
              ),
              CustomTextFormField(
                controller: _filter,
                hint: 'Filter by location, department or prefix...',
                prefixIcon: const Icon(Icons.search_rounded),
                maxLines: 1,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      if (rows.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              analysis.combinations.isEmpty
                  ? 'No location / department combinations to analyze yet.'
                  : 'No combinations match the filter.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
        )
      else
        SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            return Container(
              key: ValueKey('employee-id-combination-$index'),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.all(10),
              decoration: ShapeDecoration(
                color: Colors.blueGrey.withAlpha(40),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  // The location in bold, the department muted after it.
                  Text.rich(
                    TextSpan(
                      text: row.location,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.textTheme.bodyMedium?.color,
                        fontWeight: FontWeight.bold,
                      ),
                      children: [
                        if (row.department.isNotEmpty)
                          TextSpan(
                            text: ' · ${row.department}',
                            style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.65),
                              fontWeight: FontWeight.normal,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (row.expectedPrefix.isNotEmpty)
                    TitleValueText(
                      title: 'Prefix:',
                      style: labelStyle,
                      widgetValue: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: OutlinedChip(
                          label: row.expectedPrefix,
                          color: Colors.blue,
                          fontSize: labelStyle?.fontSize,
                          labelStyle:
                              employeeIdTextStyle(
                                context,
                                base: labelStyle,
                              )?.copyWith(
                                color: theme.brightness == Brightness.dark
                                    ? Colors.blue.shade300
                                    : Colors.blue.shade800,
                              ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                        ),
                      ),
                    ),
                  Wrap(
                    spacing: 24,
                    runSpacing: 2,
                    children: [
                      TitleValueText(
                        title: 'Matching IDs:',
                        value: '${row.matchingCount}',
                        style: labelStyle,
                      ),
                      TitleValueText(
                        title: 'Highest:',
                        value: '#${row.maxNumber}',
                        style: labelStyle,
                      ),
                      TitleValueText(
                        title: 'Next:',
                        value: '#${row.nextNumber}',
                        style: labelStyle,
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
    ];
  }

  Widget _deepDive(BuildContext context, EmployeeIdToolsProvider tools) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final specific = tools.specific;
    final running = tools.specificStatus == DataUiStatus.loading;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: ShapeDecoration(
          color: Colors.blueGrey.withAlpha(25),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.dividerColor),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              'Analyze one combination',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodyMedium?.color,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (tools.optionsStatus == DataUiStatus.initial ||
                tools.optionsStatus == DataUiStatus.loading)
              const Center(child: CircularProgressIndicator())
            else if (tools.optionsStatus == DataUiStatus.error)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedErrorCard(
                    icon: Icons.error_outline_rounded,
                    message:
                        tools.optionsError ?? 'Failed to load the locations',
                    isExpanded: true,
                  ),
                  TextButton.icon(
                    key: const ValueKey('employee-id-options-retry'),
                    onPressed: tools.loadOptions,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              )
            else if (tools.locations.isEmpty)
              Text(
                'This company has no locations you can use yet.',
                style: theme.textTheme.bodySmall,
              )
            else ...[
              EmployeeIdScopePickers(enabled: !running),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  style: employeeIdDenseButtonStyle(context),
                  key: const ValueKey('employee-id-analyze-button'),
                  onPressed: running || tools.locationId == null
                      ? null
                      : tools.analyzeSpecific,
                  icon: running
                      ? const EmployeeIdButtonSpinner()
                      : const Icon(Icons.insights_rounded),
                  label: const Text('Analyze'),
                ),
              ),
              if (specific != null)
                Column(
                  key: const ValueKey('employee-id-specific-result'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    if (specific.expectedPrefix.isNotEmpty)
                      Text(
                        specific.expectedPrefix,
                        style: employeeIdTextStyle(
                          context,
                          base: theme.textTheme.titleMedium,
                        )?.copyWith(color: Colors.blue),
                      ),
                    Wrap(
                      spacing: 24,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Highest number:',
                          value: '#${specific.maxNumber}',
                          style: labelStyle,
                        ),
                        TitleValueText(
                          title: 'Next number:',
                          value: '#${tools.specificNextNumber}',
                          style: labelStyle,
                        ),
                        TitleValueText(
                          title: 'Matching employees:',
                          value: '${specific.matchingCount}',
                          style: labelStyle,
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
