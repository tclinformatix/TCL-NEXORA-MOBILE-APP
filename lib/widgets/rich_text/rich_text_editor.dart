import 'package:material_ui/material_ui.dart';

import '../dialogs/app_dialog.dart';
import 'rich_text_controller.dart';
import 'rich_text_document.dart';

/// A rich text field: a toolbar (bold, italic, underline, strike-through,
/// headings, quote, bullet and numbered lists, link, clear formatting) over an
/// ordinary text field. It reads and writes the same HTML a web Quill editor
/// does, through a [RichTextController].
///
/// ```dart
/// final terms = RichTextController(html: record.termsText);
/// RichTextEditor(controller: terms, label: 'Terms & Conditions');
/// // later
/// final html = terms.htmlForSaving;
/// ```
class RichTextEditor extends StatefulWidget {
  final RichTextController controller;
  final String? label;
  final String? hint;
  final bool isRequired;
  final bool enabled;
  final int minLines;
  final int? maxLines;
  final String? errorText;
  final FocusNode? focusNode;

  const RichTextEditor({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.isRequired = false,
    this.enabled = true,
    this.minLines = 6,
    this.maxLines,
    this.errorText,
    this.focusNode,
  });

  @override
  State<RichTextEditor> createState() => _RichTextEditorState();
}

class _RichTextEditorState extends State<RichTextEditor> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void dispose() {
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  Future<void> _editLink() async {
    final controller = widget.controller;
    if (!controller.canLink) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Select the text to link first.')),
      );
      return;
    }
    final result = await showAppDialog<String>(
      context: context,
      builder: (_) => _LinkDialog(initial: controller.linkAtSelection ?? ''),
    );
    if (result == null) return;
    controller.setLink(result);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = widget.controller;
    final border = widget.errorText != null
        ? theme.colorScheme.error
        : theme.colorScheme.outlineVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text.rich(
            TextSpan(
              text: widget.label,
              style: theme.textTheme.labelLarge,
              children: [
                if (widget.isRequired)
                  TextSpan(
                    text: ' *',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => _Toolbar(
                  controller: controller,
                  enabled: widget.enabled,
                  onLink: _editLink,
                ),
              ),
              Divider(height: 1, color: border),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: TextField(
                  controller: controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  minLines: widget.minLines,
                  maxLines: widget.maxLines,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    hintStyle: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      color: theme.hintColor,
                    ),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    hintText: widget.hint,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              widget.errorText!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

class _Toolbar extends StatelessWidget {
  final RichTextController controller;
  final bool enabled;
  final VoidCallback onLink;

  const _Toolbar({
    required this.controller,
    required this.enabled,
    required this.onLink,
  });

  @override
  Widget build(BuildContext context) {
    Widget inline(IconData icon, String tip, int mask) => _ToolButton(
      icon: icon,
      tooltip: tip,
      active: controller.isActive(mask),
      onTap: enabled ? () => controller.toggle(mask) : null,
    );
    Widget block(String tip, RichBlock kind, {IconData? icon, String? label}) =>
        _ToolButton(
          icon: icon,
          label: label,
          tooltip: tip,
          active: controller.isBlock(kind),
          onTap: enabled ? () => controller.toggleBlock(kind) : null,
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          inline(Icons.format_bold, 'Bold', RichStyle.bold),
          inline(Icons.format_italic, 'Italic', RichStyle.italic),
          inline(Icons.format_underlined, 'Underline', RichStyle.underline),
          inline(Icons.strikethrough_s, 'Strike-through', RichStyle.strike),
          const _Gap(),
          block('Heading 1', RichBlock.heading1, label: 'H1'),
          block('Heading 2', RichBlock.heading2, label: 'H2'),
          block('Quote', RichBlock.quote, icon: Icons.format_quote),
          const _Gap(),
          block(
            'Bulleted list',
            RichBlock.bullet,
            icon: Icons.format_list_bulleted,
          ),
          block(
            'Numbered list',
            RichBlock.ordered,
            icon: Icons.format_list_numbered,
          ),
          const _Gap(),
          _ToolButton(
            icon: Icons.link,
            tooltip: 'Link',
            active: controller.linkAtSelection != null,
            onTap: enabled ? onLink : null,
          ),
          _ToolButton(
            icon: Icons.format_clear,
            tooltip: 'Clear formatting',
            active: false,
            onTap: enabled ? controller.clearFormatting : null,
          ),
        ],
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 20,
    child: VerticalDivider(
      width: 12,
      color: Theme.of(context).colorScheme.outlineVariant,
    ),
  );
}

/// A toolbar button that never takes focus from the text, so the selection it
/// acts on stays put and the keyboard stays open.
class _ToolButton extends StatelessWidget {
  final IconData? icon;
  final String? label;
  final String tooltip;
  final bool active;
  final VoidCallback? onTap;

  const _ToolButton({
    this.icon,
    this.label,
    required this.tooltip,
    required this.active,
    required this.onTap,
  }) : assert(icon != null || label != null);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = onTap == null
        ? scheme.onSurface.withValues(alpha: 0.38)
        : active
        ? scheme.primary
        : scheme.onSurfaceVariant;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          // A fixed size: an aligned container would take the whole row.
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? scheme.primary.withValues(alpha: 0.12) : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: icon != null
              ? Icon(icon, size: 20, color: color)
              : Text(
                  label!,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: color,
                  ),
                ),
        ),
      ),
    );
  }
}

class _LinkDialog extends StatefulWidget {
  final String initial;

  const _LinkDialog({required this.initial});

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  late final _url = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Link'),
    content: TextField(
      controller: _url,
      autofocus: true,
      keyboardType: TextInputType.url,
      decoration: const InputDecoration(hintText: 'https://example.com'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      if (widget.initial.isNotEmpty)
        TextButton(
          onPressed: () => Navigator.of(context).pop(''),
          child: const Text('Remove Link'),
        ),
      ElevatedButton(
        onPressed: () => Navigator.of(context).pop(_url.text.trim()),
        child: const Text('Apply'),
      ),
    ],
  );
}
