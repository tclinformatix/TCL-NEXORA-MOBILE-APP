import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/nexoraAi/nexora_ai_models.dart';
import '../../../theme/app_theme.dart';
import 'nexora_ai_blocks.dart';

/// Answers a card: the option tapped and the card's own field values.
typedef NexoraAiRespond =
    void Function(
      String interactionId,
      String optionId,
      Map<String, dynamic> values,
    );

/// A question the assistant asked, with buttons (web `InteractionCard.jsx`).
///
/// Everything on it is data the server computed; a tap sends an option id and
/// the declared fields, nothing else. Five kinds: `confirm` / `input` / `form`
/// (fields, then buttons), `choice` (each option a row that answers at once)
/// and `multi_choice` (tick rows, then a button applies them).
class NexoraAiInteractionCard extends StatefulWidget {
  final NexoraAiInteraction card;

  /// Another reply is being written: buttons wait.
  final bool busy;
  final NexoraAiRespond onRespond;
  final ValueChanged<String> onOpenLink;

  const NexoraAiInteractionCard({
    super.key,
    required this.card,
    required this.busy,
    required this.onRespond,
    required this.onOpenLink,
  });

  @override
  State<NexoraAiInteractionCard> createState() =>
      _NexoraAiInteractionCardState();
}

class _NexoraAiInteractionCardState extends State<NexoraAiInteractionCard> {
  late final Map<String, String> _values = {
    for (final field in widget.card.payload.fields) field.name: field.value,
  };
  late final Map<String, TextEditingController> _controllers = {
    for (final field in widget.card.payload.fields)
      if (field.type != 'select' && field.type != 'date')
        field.name: TextEditingController(text: field.value),
  };
  final Set<String> _selected = {};
  bool _touched = false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  NexoraAiCardPayload get _payload => widget.card.payload;
  bool get _locked =>
      widget.card.isSettled || widget.busy || widget.card.isSending;

  List<String> get _missing => [
    for (final field in _payload.fields)
      if (field.required && (_values[field.name] ?? '').trim().isEmpty)
        field.label,
  ];

  bool get _nothingPicked => _payload.isMultiChoice && _selected.isEmpty;

  void _respond(NexoraAiCardOption option) {
    if (_locked) return;
    if (!option.isDecline && (_missing.isNotEmpty || _nothingPicked)) {
      setState(() => _touched = true);
      return;
    }
    FocusScope.of(context).unfocus();
    final values = <String, dynamic>{
      for (final entry in _values.entries)
        if (entry.value.trim().isNotEmpty) entry.key: entry.value.trim(),
    };
    if (_payload.isMultiChoice) {
      values['selected'] = [
        for (final pick in _payload.picks)
          if (_selected.contains(pick.id)) pick.id,
      ];
    }
    widget.onRespond(widget.card.id, option.id, values);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final card = widget.card;
    final settled = card.isSettled;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: settled ? scheme.surfaceContainerLow : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: settled
              ? scheme.outlineVariant.withAlpha(120)
              : AppTheme.primaryColor.withAlpha(110),
          width: settled ? 1 : 1.4,
        ),
        boxShadow: settled
            ? null
            : [
                BoxShadow(
                  color: AppTheme.primaryColor.withAlpha(22),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      // Its own (clear) Material, so checkbox rows and buttons draw their ink
      // above the card's background rather than under it.
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    settled
                        ? Icons.task_alt_rounded
                        : Icons.question_answer_outlined,
                    size: 18,
                    color: settled
                        ? scheme.onSurfaceVariant
                        : AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _payload.title.isEmpty
                          ? 'Confirm this action'
                          : _payload.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (_payload.summary.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _payload.summary,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                ),
              ],
              if (_payload.facts.isNotEmpty) ...[
                const SizedBox(height: 10),
                _Facts(facts: _payload.facts),
              ],
              for (final warning in _payload.warnings) ...[
                const SizedBox(height: 8),
                _Warning(text: warning),
              ],
              if (_payload.isMultiChoice && !settled) ...[
                const SizedBox(height: 6),
                for (final pick in _payload.picks)
                  CheckboxListTile(
                    value: _selected.contains(pick.id),
                    onChanged: _locked
                        ? null
                        : (on) => setState(() {
                            if (on == true) {
                              _selected.add(pick.id);
                            } else {
                              _selected.remove(pick.id);
                            }
                          }),
                    title: Text(pick.label, style: theme.textTheme.bodySmall),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
              if (_payload.isChoice && !settled) ...[
                const SizedBox(height: 8),
                for (final option in _payload.actions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _ChoiceRow(
                      label: option.label,
                      onTap: _locked ? null : () => _respond(option),
                    ),
                  ),
              ],
              if (_payload.fields.isNotEmpty && !settled) ...[
                const SizedBox(height: 4),
                for (final field in _payload.fields)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _field(field),
                  ),
              ],
              if (_touched &&
                  !settled &&
                  (_missing.isNotEmpty || _nothingPicked)) ...[
                const SizedBox(height: 8),
                _Warning(
                  error: true,
                  text: _nothingPicked
                      ? 'Tick at least one to continue.'
                      : '${_missing.join(' and ')} ${_missing.length > 1 ? 'are' : 'is'} needed.',
                ),
              ],
              if (_payload.references.isNotEmpty) ...[
                const SizedBox(height: 10),
                NexoraAiReferenceChips(
                  references: _payload.references,
                  onOpen: widget.onOpenLink,
                ),
              ],
              const SizedBox(height: 10),
              if (settled)
                NexoraAiTurnNote(
                  icon: card.failed ? Icons.close_rounded : Icons.check_rounded,
                  text: nexoraAiSettledLabel(card),
                  error: card.failed,
                )
              else if (!_payload.isChoice || _payload.decline != null)
                _buttons(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    final sending = widget.card.isSending;
    final decline = _payload.decline;
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        if (decline != null)
          TextButton(
            onPressed: _locked ? null : () => _respond(decline),
            child: Text(decline.label),
          ),
        if (!_payload.isChoice)
          for (final option in _payload.actions) _actionButton(option, sending),
      ],
    );
  }

  Widget _actionButton(NexoraAiCardOption option, bool sending) {
    final onPressed = _locked ? null : () => _respond(option);
    final label = sending
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(option.label);
    return switch (option.variant) {
      'primary' => FilledButton(onPressed: onPressed, child: label),
      'danger' => FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerColor),
        onPressed: onPressed,
        child: label,
      ),
      _ => OutlinedButton(onPressed: onPressed, child: label),
    };
  }

  Widget _field(NexoraAiCardField field) {
    final theme = Theme.of(context);
    final label = field.required ? '${field.label} *' : field.label;
    final decoration = InputDecoration(
      labelText: label,
      hintText: field.placeholder.isEmpty ? null : field.placeholder,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );

    switch (field.type) {
      case 'select':
        // The options are ids (often UUIDs): never a free-text box.
        final value = _values[field.name];
        final known = field.options.any((o) => o.id == value);
        return DropdownButtonFormField<String>(
          initialValue: known ? value : null,
          isExpanded: true,
          decoration: decoration.copyWith(
            hintText: field.placeholder.isEmpty
                ? 'Choose one…'
                : field.placeholder,
          ),
          items: [
            for (final option in field.options)
              DropdownMenuItem(
                value: option.id,
                child: Text(option.label, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _locked
              ? null
              : (picked) => setState(() => _values[field.name] = picked ?? ''),
        );
      case 'date':
        final value = _values[field.name] ?? '';
        final parsed = DateTime.tryParse(value);
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _locked
              ? null
              : () async {
                  final now = DateTime.now();
                  final picked = await showAppDatePicker(
                    context: context,
                    initialDate: parsed ?? now,
                    firstDate: DateTime(now.year - 5),
                    lastDate: DateTime(now.year + 5),
                  );
                  if (picked == null || !mounted) return;
                  setState(
                    () => _values[field.name] = DateFormat(
                      'yyyy-MM-dd',
                    ).format(picked),
                  );
                },
          child: InputDecorator(
            decoration: decoration.copyWith(
              suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
            ),
            isEmpty: value.isEmpty,
            child: Text(
              parsed == null ? value : DateFormat('dd MMM yyyy').format(parsed),
              style: theme.textTheme.bodyMedium,
            ),
          ),
        );
      default:
        return TextField(
          controller: _controllers[field.name],
          enabled: !_locked,
          minLines: field.type == 'textarea' ? 2 : 1,
          maxLines: field.type == 'textarea' ? 5 : 1,
          keyboardType: field.type == 'number'
              ? const TextInputType.numberWithOptions(signed: true)
              : field.type == 'textarea'
              ? TextInputType.multiline
              : TextInputType.text,
          textCapitalization: field.type == 'number'
              ? TextCapitalization.none
              : TextCapitalization.sentences,
          decoration: decoration,
          style: theme.textTheme.bodyMedium,
          onChanged: (text) => setState(() => _values[field.name] = text),
        );
    }
  }
}

class _Facts extends StatelessWidget {
  final List<NexoraAiFact> facts;

  const _Facts({required this.facts});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withAlpha(160),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (final fact in facts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      fact.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Text(
                      fact.value,
                      textAlign: TextAlign.right,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: fact.emphasis
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: fact.emphasis ? AppTheme.primaryColor : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Warning extends StatelessWidget {
  final String text;
  final bool error;

  const _Warning({required this.text, this.error = false});

  @override
  Widget build(BuildContext context) {
    final color = error ? AppTheme.dangerColor : Colors.amber.shade800;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _ChoiceRow({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant.withAlpha(140)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: onTap == null ? scheme.onSurfaceVariant : null,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: onTap == null ? scheme.outline : AppTheme.primaryColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
