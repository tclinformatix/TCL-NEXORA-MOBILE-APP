import 'package:material_ui/material_ui.dart';

import '../../models/signatory_details_model.dart';
import 'signatory_layer_cards.dart';
import 'signatory_modal_shell.dart';

/// A record's earlier approval rounds, one at a time, newest first - a page of
/// the signatory modal, opened from the chain's history button.
///
/// Reads the `signatory_history` the details response already carried; nothing
/// is fetched. Every round is read-only.
class SignatoryHistoryPage extends StatefulWidget {
  final String featureTitle;
  final SignatoryHistory history;

  const SignatoryHistoryPage({
    super.key,
    required this.featureTitle,
    required this.history,
  });

  @override
  State<SignatoryHistoryPage> createState() => _SignatoryHistoryPageState();
}

class _SignatoryHistoryPageState extends State<SignatoryHistoryPage> {
  /// Index into [SignatoryHistory.rounds]; 0 is the most recent past round.
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final rounds = widget.history.rounds;
    final current = rounds.isEmpty ? null : rounds[_index];

    return ColoredBox(
      color: signatoryModalBackground(context),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
            child: SignatoryModalHeader(
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: Text(
                current == null
                    ? '${widget.featureTitle} History'
                    : '${widget.featureTitle} History — Round ${current.round}',
              ),
            ),
          ),
          Expanded(
            child: current == null
                ? _empty(context)
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [SignatoryLayerCards(layers: current.layers)],
                  ),
          ),
          if (current != null) _roundSwitcher(context, rounds.length),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            const Icon(Icons.description_outlined, size: 48),
            Text(
              'No history data available',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              'This record has no previous approval rounds.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundSwitcher(BuildContext context, int total) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: Row(
          children: [
            OutlinedButton.icon(
              // Older rounds sit further along the list.
              onPressed: _index < total - 1
                  ? () => setState(() => _index++)
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
              label: const Text('Previous'),
            ),
            Expanded(
              child: Text(
                'Round ${total - _index} of $total',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            OutlinedButton.icon(
              onPressed: _index > 0 ? () => setState(() => _index--) : null,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right_rounded),
              label: const Text('Next'),
            ),
          ],
        ),
      ),
    );
  }
}
