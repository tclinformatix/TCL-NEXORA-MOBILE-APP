import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import 'requisition_widgets.dart';

/// The day a sheet is for, with steps to the days either side and a picker.
class RequisitionDayBar extends StatelessWidget {
  final DateTime day;
  final bool isToday;
  final ValueChanged<int> onShift;
  final ValueChanged<DateTime> onPick;

  /// Offered only while another day is shown.
  final VoidCallback onToday;

  const RequisitionDayBar({
    super.key,
    required this.day,
    required this.isToday,
    required this.onShift,
    required this.onPick,
    required this.onToday,
  });

  Future<void> _pick(BuildContext context) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) onPick(picked);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: () => onShift(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: () => _pick(context),
                icon: const Icon(Icons.event_rounded, size: 18),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${DateFormat('EEE, d MMM yyyy').format(day)}'
                    '${isToday ? ' · Today' : ''}',
                    style: Theme.of(context).cardTitle,
                  ),
                ),
              ),
            ),
            if (!isToday)
              TextButton(onPressed: onToday, child: const Text('Today')),
            IconButton(
              tooltip: 'Next day',
              onPressed: () => onShift(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
