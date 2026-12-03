import 'package:material_ui/material_ui.dart';

import '../../../models/nexoraAi/nexora_ai_models.dart';
import '../../../theme/app_theme.dart';
import 'nexora_ai_message_bubble.dart';

/// The input at the bottom of the chat: files waiting to go, an attach
/// button, the text field (it grows to five lines, then scrolls) and send,
/// which turns into stop while a reply is being written.
class NexoraAiComposer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final List<NexoraAiPendingFile> files;
  final bool streaming;

  /// A rate limit is counting down: nothing can be sent until it ends.
  final bool waiting;
  final bool canSend;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final VoidCallback onAttach;
  final ValueChanged<String> onRemoveFile;

  const NexoraAiComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.files,
    required this.streaming,
    required this.waiting,
    required this.canSend,
    required this.onSend,
    required this.onStop,
    required this.onAttach,
    required this.onRemoveFile,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: files.isEmpty
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: files.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 6),
                            itemBuilder: (context, index) {
                              final file = files[index];
                              return NexoraAiFileChip(
                                name: file.name,
                                sizeBytes: file.sizeBytes,
                                uploading: file.uploading,
                                onRemove: () => onRemoveFile(file.localId),
                              );
                            },
                          ),
                        ),
                      ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: scheme.outlineVariant.withAlpha(110),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Attach a file',
                      onPressed: streaming ? null : onAttach,
                      icon: const Icon(Icons.attach_file_rounded),
                      color: scheme.onSurfaceVariant,
                    ),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        minLines: 1,
                        maxLines: 5,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: theme.textTheme.bodyMedium,
                        decoration: InputDecoration(
                          isCollapsed: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          hintText: waiting
                              ? 'Waiting for the assistant to free up…'
                              : 'Ask Nexora AI anything…',
                          hintStyle: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant.withAlpha(170),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _SendButton(
                      streaming: streaming,
                      enabled: canSend,
                      onSend: onSend,
                      onStop: onStop,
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

class _SendButton extends StatelessWidget {
  final bool streaming;
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onStop;

  const _SendButton({
    required this.streaming,
    required this.enabled,
    required this.onSend,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = streaming || enabled;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: streaming
            ? scheme.inverseSurface
            : enabled
            ? AppTheme.primaryColor
            : scheme.surfaceContainerHighest,
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: streaming ? onStop : (enabled ? onSend : null),
          child: Tooltip(
            message: streaming ? 'Stop' : 'Send',
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: animation,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: Icon(
                streaming ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                key: ValueKey(streaming),
                size: 22,
                color: streaming
                    ? scheme.onInverseSurface
                    : active
                    ? Colors.white
                    : scheme.onSurfaceVariant.withAlpha(140),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
