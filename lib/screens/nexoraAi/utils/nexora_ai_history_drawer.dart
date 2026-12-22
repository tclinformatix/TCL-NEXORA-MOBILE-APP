import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/nexoraAi/nexora_ai_models.dart';
import '../../../providers/nexoraAiProviders/nexora_ai_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';

/// "Today", "Yesterday", "3 days ago", or the date.
String nexoraAiRelativeDay(DateTime? at, DateTime now) {
  if (at == null) return '';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  return DateFormat('dd MMM yyyy').format(at);
}

/// Past conversations, in the chat's end drawer: open one, rename it, or
/// take it off the list.
class NexoraAiHistoryDrawer extends StatelessWidget {
  final VoidCallback onNewChat;

  const NexoraAiHistoryDrawer({super.key, required this.onNewChat});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NexoraAiProvider>();
    final theme = Theme.of(context);
    final conversations = provider.conversations;

    // The same frame as the app drawer and the filter drawers: the theme's
    // see-through drawer colour over a blur of the chat behind it.
    return Drawer(
      width: (MediaQuery.sizeOf(context).width * 0.75)
          .clamp(250.0, 380.0)
          .toDouble(),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.statusBarStyle(theme.brightness),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Your conversations',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: ElevatedButton.icon(
                    onPressed: provider.isStreaming
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            onNewChat();
                          },
                    icon: const Icon(Icons.add_comment_outlined),
                    label: const Text('New chat'),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => provider.refreshConversations(quiet: true),
                    child: _body(context, provider, conversations),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    NexoraAiProvider provider,
    List<NexoraAiConversation> conversations,
  ) {
    final theme = Theme.of(context);
    Widget message(String text, {VoidCallback? retry}) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (retry != null)
          Center(
            child: TextButton(onPressed: retry, child: const Text('Try again')),
          ),
      ],
    );

    switch (provider.conversationsStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        if (conversations.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
      case DataUiStatus.error:
        if (conversations.isEmpty) {
          return message(
            provider.conversationsError ??
                'Your conversations could not be loaded.',
            retry: provider.refreshConversations,
          );
        }
      case DataUiStatus.empty:
        return message('No conversations yet.');
      case DataUiStatus.loaded:
        break;
    }

    final now = DateTime.now();
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 200) {
          provider.loadMoreConversations();
        }
        return false;
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount:
            conversations.length + (provider.hasMoreConversations ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == conversations.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          final conversation = conversations[index];
          return _ConversationTile(
            conversation: conversation,
            active: conversation.id == provider.conversationId,
            meta: [
              nexoraAiRelativeDay(
                conversation.lastMessageAt ?? conversation.createdAt,
                now,
              ),
              if (conversation.messageCount > 0)
                '${conversation.messageCount} messages',
            ].where((part) => part.isNotEmpty).join(' · '),
            enabled: !provider.isStreaming,
            onOpen: () {
              Navigator.of(context).pop();
              provider.openThread(conversation.id);
            },
            onRename: () => _rename(context, provider, conversation),
            onRemove: () async {
              if (await provider.archive(conversation.id)) {
                CustomToast.showToast(
                  'Conversation removed',
                  type: ToastType.success,
                );
              } else {
                CustomToast.showToast(
                  provider.conversationsError ??
                      'The conversation could not be removed.',
                  type: ToastType.error,
                );
              }
            },
          );
        },
      ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    NexoraAiProvider provider,
    NexoraAiConversation conversation,
  ) async {
    final title = await showAppDialog<String>(
      context: context,
      builder: (context) => _RenameDialog(initial: conversation.title),
    );
    if (title == null) return;
    final ok = await provider.rename(conversation.id, title);
    if (!ok) {
      CustomToast.showToast(
        provider.conversationsError ?? 'The conversation could not be renamed.',
        type: ToastType.error,
      );
    }
  }
}

class _ConversationTile extends StatelessWidget {
  final NexoraAiConversation conversation;
  final bool active;
  final String meta;
  final bool enabled;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onRemove;

  const _ConversationTile({
    required this.conversation,
    required this.active,
    required this.meta,
    required this.enabled,
    required this.onOpen,
    required this.onRename,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          selected: active,
          selectedTileColor: AppTheme.secondaryColor.withAlpha(40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.only(left: 12, right: 0),
          enabled: enabled,
          onTap: onOpen,
          onLongPress: onRename,
          title: Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              conversation.displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodyMedium?.color,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                fontStyle: conversation.title.isEmpty ? FontStyle.italic : null,
              ),
            ),
          ),
          subtitle: meta.isEmpty
              ? null
              : Text(meta, style: theme.textTheme.labelLarge),
          trailing: PopupMenuButton<String>(
            tooltip: 'More',
            enabled: enabled,
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (choice) =>
                choice == 'rename' ? onRename() : onRemove(),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'rename',
                child: ListTile(
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Rename'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'remove',
                child: ListTile(
                  leading: Icon(Icons.archive_outlined),
                  title: Text('Remove from list'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  final String initial;

  /// The server's limit on a title.
  static const maxLength = 160;

  const _RenameDialog({required this.initial});

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initial.length,
        );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_controller.text.trim());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.labelLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return AlertDialog(
      title: const Text('Rename conversation'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomTextFormField(
              controller: _controller,
              hint: 'Name this conversation',
              autoFocus: true,
              inputFormatters: [
                LengthLimitingTextInputFormatter(_RenameDialog.maxLength),
              ],
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 6),
            // The hint wraps beside the count instead of being cut off by it.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Leave it empty to let Nexora name it.',
                    style: small,
                  ),
                ),
                const SizedBox(width: 12),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (context, value, _) => Text(
                    '${value.text.characters.length}/${_RenameDialog.maxLength}',
                    style: small,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
