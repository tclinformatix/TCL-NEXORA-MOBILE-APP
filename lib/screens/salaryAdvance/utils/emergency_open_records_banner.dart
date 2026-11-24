import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../../routes/app_routes.dart';
import '../emergency_advance_payouts_screen.dart'
    show EmergencyAdvancePayoutsArgs;

/// Which of the open emergency requests a page cares about: the page people
/// disburse advances from shows the advance ones, a page people pay salaries
/// from shows the payable ones.
enum EmergencyBannerFocus { all, advance, payroll }

/// The company's emergency requests still waiting for money, for the pages
/// people pay from (Salary Advance Management): what to pay from payroll, which
/// advances to disburse and which requests are waiting for an advance to be
/// raised, each linking to the emergency list on that next step.
///
/// Says nothing without the emergency permission (the summary is refused), while
/// it loads, on any failure, or when nothing is open — it must never get in the
/// way of the page around it.
class EmergencyOpenRecordsBanner extends StatefulWidget {
  final int companyId;
  final EmergencyBannerFocus focus;

  const EmergencyOpenRecordsBanner({
    super.key,
    required this.companyId,
    this.focus = EmergencyBannerFocus.all,
  });

  @override
  State<EmergencyOpenRecordsBanner> createState() =>
      _EmergencyOpenRecordsBannerState();
}

class _EmergencyOpenRecordsBannerState
    extends State<EmergencyOpenRecordsBanner> {
  EmergencyAdvanceSummary? _summary;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(EmergencyOpenRecordsBanner old) {
    super.didUpdateWidget(old);
    if (old.companyId != widget.companyId) _load();
  }

  Future<void> _load() async {
    final token = ++_token;
    final companyId = widget.companyId;
    EmergencyAdvanceSummary? summary;
    try {
      summary = await context
          .read<EmergencyAdvancePayoutRepository>()
          .fetchSummary(companyId: companyId);
    } catch (_) {
      summary = null;
    }
    if (!mounted || token != _token) return;
    setState(() => _summary = summary);
  }

  void _open({String? nextAction}) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.emergencyAdvancePayouts,
      arguments: EmergencyAdvancePayoutsArgs(
        companyId: widget.companyId,
        nextAction: nextAction,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    if (summary == null) return const SizedBox.shrink();
    final focus = widget.focus;
    final items = [
      if (focus != EmergencyBannerFocus.advance && summary.payableNow > 0)
        (
          key: EmergencyAdvanceNextAction.payFromPayroll,
          count: summary.payableNow,
          text: 'to pay from payroll',
        ),
      if (focus != EmergencyBannerFocus.payroll && summary.toDisburse > 0)
        (
          key: EmergencyAdvanceNextAction.disburseAdvance,
          count: summary.toDisburse,
          text: summary.toDisburse == 1
              ? 'advance to disburse'
              : 'advances to disburse',
        ),
      if (focus != EmergencyBannerFocus.payroll && summary.needsAdvance > 0)
        (
          key: EmergencyAdvanceNextAction.startAdvance,
          count: summary.needsAdvance,
          text: 'waiting for an advance to be raised',
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final total = items.fold<int>(0, (n, item) => n + item.count);
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      color: Colors.orange.withAlpha(30),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                const Icon(Icons.crisis_alert_rounded, color: Colors.orange),
                Expanded(
                  child: Text(
                    '$total emergency request${total == 1 ? '' : 's'} '
                    'waiting for money',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final item in items)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text('${item.count} ${item.text}'),
                    onPressed: () => _open(nextAction: item.key),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _open,
                child: const Text('Open emergency requests'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
