import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/nexoraAi/nexora_ai_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'nexora_ai_blocks.dart';
import 'nexora_ai_interaction_card.dart';

/// The assistant's mark, beside its turns and in the app bar.
class NexoraAiAvatar extends StatelessWidget {
  final double size;

  const NexoraAiAvatar({super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.primaryColor.withAlpha(40),
            AppTheme.secondaryColor.withAlpha(36),
          ],
        ),
        border: Border.all(color: AppTheme.primaryColor.withAlpha(60)),
      ),
      child: Image.asset(
        'assets/logos/nexora_logo_no_text.png',
        fit: BoxFit.contain,
      ),
    );
  }
}

/// Fades and slides a turn in the first time it is built, when it arrived
/// while the chat was open. A reopened thread appears at once.
class NexoraAiAppear extends StatefulWidget {
  final bool animate;
  final bool fromRight;
  final Widget child;

  const NexoraAiAppear({
    super.key,
    required this.animate,
    required this.child,
    this.fromRight = false,
  });

  @override
  State<NexoraAiAppear> createState() => _NexoraAiAppearState();
}

class _NexoraAiAppearState extends State<NexoraAiAppear>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: widget.animate ? 0 : 1,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(widget.fromRight ? 0.06 : -0.04, 0.18),
          end: Offset.zero,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// One turn (guide §3 render order): text, findings, facts, BOQ note, cards,
/// links, "Assumed", then whether it failed or was stopped.
///
/// The text is plain: model output is never rendered as Markdown or HTML.
class NexoraAiMessageBubble extends StatelessWidget {
  final NexoraAiMessage message;
  final bool busy;
  final NexoraAiRespond onRespond;
  final ValueChanged<String> onOpenLink;
  final ValueChanged<NexoraAiAttachment> onOpenAttachment;

  const NexoraAiMessageBubble({
    super.key,
    required this.message,
    required this.busy,
    required this.onRespond,
    required this.onOpenLink,
    required this.onOpenAttachment,
  });

  void _copy(BuildContext context) {
    if (message.content.trim().isEmpty) return;
    HapticFeedback.mediumImpact();
    Clipboard.setData(ClipboardData(text: message.content));
    CustomToast.showToast('Copied', type: ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    return message.isUser ? _user(context) : _assistant(context);
  }

  Widget _user(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    return NexoraAiAppear(
      animate: message.live,
      fromRight: true,
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width * 0.8),
          child: GestureDetector(
            onLongPress: () => _copy(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.primaryColor, AppTheme.primaryColorActive],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withAlpha(40),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (message.content.isNotEmpty)
                    Text(
                      message.content,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        height: 1.4,
                      ),
                    ),
                  if (message.attachments.isNotEmpty) ...[
                    if (message.content.isNotEmpty) const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final file in message.attachments)
                          NexoraAiFileChip(
                            name: file.originalName,
                            sizeBytes: file.sizeBytes,
                            onDark: true,
                            onTap: () => onOpenAttachment(file),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _assistant(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final blocks = message.blocks;
    final findings = nexoraAiVisibleFindings(blocks.findings);
    final children = <Widget>[];

    void add(Widget child) {
      if (children.isNotEmpty) children.add(const SizedBox(height: 8));
      children.add(child);
    }

    // No bubble at all until there is text: the typing dots say "waiting".
    if (message.content.isNotEmpty) {
      add(
        GestureDetector(
          onLongPress: () => _copy(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: message.isFailed
                  ? AppTheme.dangerColor.withAlpha(20)
                  : scheme.surfaceContainerHigh,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
            ),
            child: Text(
              message.content,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ),
        ),
      );
    }
    if (findings.isNotEmpty) add(NexoraAiFindings(findings: findings));
    if (blocks.facts.isNotEmpty) add(NexoraAiFactChips(facts: blocks.facts));
    if (blocks.boqIngest != null) add(const NexoraAiBoqNote());
    for (final card in message.interactions) {
      add(
        NexoraAiInteractionCard(
          key: ValueKey('card-${card.id}'),
          card: card,
          busy: busy,
          onRespond: onRespond,
          onOpenLink: onOpenLink,
        ),
      );
    }
    if (blocks.references.isNotEmpty) {
      add(
        NexoraAiReferenceChips(
          references: blocks.references,
          onOpen: onOpenLink,
        ),
      );
    }
    if (blocks.assumed.isNotEmpty) {
      add(
        NexoraAiTurnNote(
          icon: Icons.info_outline_rounded,
          text: 'Assumed: ${blocks.assumed.join(', ')}',
        ),
      );
    }
    if (message.isFailed) {
      add(
        NexoraAiTurnNote(
          icon: Icons.error_outline_rounded,
          text: message.error ?? 'This answer could not be completed.',
          error: true,
        ),
      );
    }
    if (message.isCancelled) {
      add(
        const NexoraAiTurnNote(
          icon: Icons.stop_circle_outlined,
          text: 'Stopped',
        ),
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();

    // A turn carrying a table or a card takes the full width; prose keeps a
    // shorter measure.
    final wide =
        findings.isNotEmpty ||
        message.interactions.isNotEmpty ||
        blocks.facts.isNotEmpty;
    final width = MediaQuery.sizeOf(context).width;

    return NexoraAiAppear(
      animate: message.live,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: NexoraAiAvatar(),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: wide ? double.infinity : width * 0.82,
              ),
              // Not in an AnimatedSize: streamed text grows every few frames,
              // and an easing height would trail it and clip the last line.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String nexoraAiFileSize(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// A file in a message or waiting in the composer.
class NexoraAiFileChip extends StatelessWidget {
  final String name;
  final int sizeBytes;
  final bool uploading;
  final bool onDark;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const NexoraAiFileChip({
    super.key,
    required this.name,
    this.sizeBytes = 0,
    this.uploading = false,
    this.onDark = false,
    this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = onDark ? Colors.white : scheme.onSurface;
    final size = nexoraAiFileSize(sizeBytes);
    return Material(
      color: onDark ? Colors.white.withAlpha(36) : scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, 6, onRemove == null ? 10 : 2, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (uploading)
                SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: foreground,
                  ),
                )
              else
                Icon(
                  Icons.insert_drive_file_outlined,
                  size: 16,
                  color: foreground,
                ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!uploading && size.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  size,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground.withAlpha(170),
                  ),
                ),
              ],
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  tooltip: 'Remove $name',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: 16,
                  icon: Icon(Icons.close_rounded, color: foreground),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
