import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/nexoraAi/nexora_ai_models.dart';
import '../../models/permission_models.dart';
import '../../providers/nexoraAiProviders/nexora_ai_provider.dart';
import '../../repositories/nexoraAiRepositories/nexora_ai_stream.dart';
import '../../routes/app_links.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import 'utils/nexora_ai_access.dart';
import 'utils/nexora_ai_blocks.dart';
import 'utils/nexora_ai_composer.dart';
import 'utils/nexora_ai_history_drawer.dart';
import 'utils/nexora_ai_message_bubble.dart';

/// Nexora AI: a chat with the assistant, opened from the drawer's quick
/// actions and pushed over whatever was on screen.
///
/// Replies stream in word by word. Under a reply sit what the server worked
/// out (tables, figures, links into the app) and the cards through which the
/// assistant asks before it changes anything. The conversation lives in
/// [NexoraAiProvider], so leaving the chat and coming back resumes it.
class NexoraAiScreen extends StatefulWidget {
  /// Who may use it; [checkNexoraAiAccess] unless a test says otherwise.
  final Future<bool> Function(BuildContext context)? checkAccess;

  const NexoraAiScreen({super.key, this.checkAccess});

  @override
  State<NexoraAiScreen> createState() => _NexoraAiScreenState();
}

class _NexoraAiScreenState extends State<NexoraAiScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final ScrollController _scroll = ScrollController();

  bool? _allowed;
  bool _showJump = false;
  int _seenScrollSignal = 0;
  StreamSubscription<NexoraAiNavigation>? _navigations;
  Timer? _navigateTimer;
  Timer? _countdown;

  NexoraAiProvider get _provider => context.read<NexoraAiProvider>();

  @override
  void initState() {
    super.initState();
    _input.addListener(_onInputChanged);
    _scroll.addListener(_onScroll);
    _seenScrollSignal = _provider.scrollSignal;
    _navigations = _provider.navigations.listen(_onNavigate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final check = widget.checkAccess;
    final allowed = check != null
        ? await check(context)
        : cachedNexoraAiAccess(context) == true ||
              await checkNexoraAiAccess(context, forceRefresh: true);
    if (!mounted) return;
    setState(() => _allowed = allowed);
    if (allowed) unawaited(_provider.ensureLoaded());
  }

  @override
  void dispose() {
    _navigations?.cancel();
    _navigateTimer?.cancel();
    _countdown?.cancel();
    _input
      ..removeListener(_onInputChanged)
      ..dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onInputChanged() => setState(() {});

  void _onScroll() {
    // The list is reversed: offset 0 is the newest message.
    final show = _scroll.hasClients && _scroll.offset > 240;
    if (show != _showJump) setState(() => _showJump = show);
  }

  void _jumpToLatest() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  /// The assistant created something and asked to show it. Followed only
  /// while the chat is the page on top, and pushed over it, so back returns
  /// to the conversation.
  void _onNavigate(NexoraAiNavigation navigation) {
    _navigateTimer?.cancel();
    _navigateTimer = Timer(navigation.delay, () {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      _openLink(navigation.href, quiet: true);
    });
  }

  /// Opens a link from a reply. The server writes **web** paths; [AppLinks]
  /// knows which of them the app has a page for.
  void _openLink(String href, {bool quiet = false}) {
    final link = AppLinks.resolve(href);
    if (link is PageLink) {
      FocusScope.of(context).unfocus();
      AppRoutes.navigatorKey.currentState?.pushNamed(
        link.route,
        arguments: link.arguments,
      );
      return;
    }
    if (!quiet) {
      CustomToast.showToast(
        'That page is not in the app yet. Open it on the web.',
        type: ToastType.info,
      );
    }
  }

  Future<void> _openAttachment(NexoraAiAttachment file) async {
    try {
      await _provider.openAttachment(file);
    } catch (_) {
      CustomToast.showToast(
        'This file could not be opened. Please try again.',
        type: ToastType.error,
      );
    }
  }

  Future<void> _send() async {
    final provider = _provider;
    final text = _input.text;
    if (!provider.canSend(text)) return;
    // A buzz, not a step: sending must not wait for the platform to answer.
    unawaited(HapticFeedback.lightImpact());
    _input.clear();
    final sent = await provider.send(text);
    // Not sent at all: give the text back rather than lose it.
    if (!sent && mounted && _input.text.isEmpty) _input.text = text;
  }

  Future<void> _attach() async {
    final List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles();
    } catch (_) {
      CustomToast.showToast(
        'Files could not be opened.',
        type: ToastType.error,
      );
      return;
    }
    for (final file in files) {
      if (!mounted) return;
      try {
        final bytes = await file.readAsBytes();
        await _provider.attachFile(name: file.name, bytes: bytes);
      } catch (_) {
        CustomToast.showToast(
          '${file.name} could not be read.',
          type: ToastType.error,
        );
      }
    }
  }

  void _newChat() {
    _input.clear();
    _provider.startNewConversation();
  }

  void _useSuggestion(String text) {
    _input
      ..text = text
      ..selection = TextSelection.collapsed(offset: text.length);
    _inputFocus.requestFocus();
  }

  /// Ticks once a second while a rate limit counts down.
  void _syncCountdown(NexoraAiProvider provider) {
    if (provider.isWaiting) {
      _countdown ??= Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        if (!_provider.isWaiting) {
          timer.cancel();
          _countdown = null;
        }
        setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NexoraAiProvider>();
    _syncCountdown(provider);

    if (provider.scrollSignal != _seenScrollSignal) {
      _seenScrollSignal = provider.scrollSignal;
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToLatest());
    }

    final allowed = _allowed;
    return Scaffold(
      key: _scaffoldKey,
      appBar: _appBar(context, provider),
      endDrawer: allowed == true
          ? NexoraAiHistoryDrawer(onNewChat: _newChat)
          : null,
      body: allowed == null
          ? const Center(child: CircularProgressIndicator())
          : !allowed
          ? Center(
              child: NoPermissionDialog(
                requiredPermission: PermissionCheckRequest(
                  PermissionFeature.nexoraAi,
                  PermissionAction.view,
                ),
              ),
            )
          : Column(
              children: [
                Expanded(child: _transcript(context, provider)),
                _Banner(provider: provider),
                NexoraAiComposer(
                  controller: _input,
                  focusNode: _inputFocus,
                  files: provider.pendingFiles,
                  streaming: provider.isStreaming,
                  waiting: provider.isWaiting,
                  canSend: provider.canSend(_input.text),
                  onSend: _send,
                  onStop: provider.stop,
                  onAttach: _attach,
                  onRemoveFile: provider.removePendingFile,
                ),
              ],
            ),
    );
  }

  PreferredSizeWidget _appBar(BuildContext context, NexoraAiProvider provider) {
    final theme = Theme.of(context);
    final title = provider.currentConversation?.title ?? '';
    final subtitle = provider.isStreaming
        ? 'Thinking…'
        : title.isNotEmpty
        ? title
        : 'Ready';
    final canStartNew =
        !provider.isStreaming &&
        (provider.conversationId != null || provider.messages.isNotEmpty);

    return AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          const NexoraAiAvatar(size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Nexora AI',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, ?current],
                  ),
                  child: Row(
                    key: ValueKey(subtitle),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: provider.isStreaming
                              ? Colors.amber.shade700
                              : Colors.green,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: _allowed == true
          ? [
              IconButton(
                tooltip: 'New chat',
                onPressed: canStartNew ? _newChat : null,
                icon: const Icon(Icons.add_comment_outlined),
              ),
              IconButton(
                tooltip: 'Conversations',
                onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
                icon: const Icon(Icons.history_rounded),
              ),
              const SizedBox(width: 4),
            ]
          : null,
    );
  }

  Widget _transcript(BuildContext context, NexoraAiProvider provider) {
    final Widget content;
    if (provider.isLoadingThread) {
      content = const Center(
        key: ValueKey('loading'),
        child: CircularProgressIndicator(),
      );
    } else if (provider.messages.isEmpty) {
      content = _EmptyState(
        key: const ValueKey('empty'),
        onSuggestion: _useSuggestion,
      );
    } else {
      content = KeyedSubtree(
        key: ValueKey('thread-${provider.conversationId}'),
        child: _messages(provider),
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: content,
          ),
        ),
        Positioned(
          right: 14,
          bottom: 10,
          child: IgnorePointer(
            ignoring: !_showJump,
            child: AnimatedScale(
              scale: _showJump ? 1 : 0.6,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: AnimatedOpacity(
                opacity: _showJump ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: FloatingActionButton.small(
                  heroTag: 'nexora-ai-latest',
                  tooltip: 'Latest message',
                  onPressed: _jumpToLatest,
                  child: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _messages(NexoraAiProvider provider) {
    final messages = provider.messages;
    final typing = provider.awaitingFirstToken;
    final offset = typing ? 1 : 0;

    // Reversed, so the newest turn sits on the composer: a growing reply and
    // the keyboard opening keep it in view without any scrolling code.
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      itemCount: messages.length + offset,
      // Keys, so a new turn arriving at the bottom keeps every other turn's
      // state (a half-filled card, an opened table) where it was.
      findChildIndexCallback: (key) {
        if (key is! ValueKey<String>) return null;
        if (key.value == '_typing') return typing ? 0 : null;
        final index = messages.indexWhere((m) => m.key == key.value);
        return index == -1 ? null : messages.length - 1 - index + offset;
      },
      itemBuilder: (context, index) {
        if (typing && index == 0) {
          return const Padding(
            key: ValueKey('_typing'),
            padding: EdgeInsets.only(top: 4),
            child: NexoraAiAppear(
              animate: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NexoraAiAvatar(),
                  SizedBox(width: 8),
                  NexoraAiTypingIndicator(),
                ],
              ),
            ),
          );
        }
        final message = messages[messages.length - 1 - (index - offset)];
        return Padding(
          key: ValueKey(message.key),
          padding: const EdgeInsets.only(top: 14),
          child: NexoraAiMessageBubble(
            message: message,
            busy: provider.isStreaming,
            onRespond: provider.respondTo,
            onOpenLink: _openLink,
            onOpenAttachment: _openAttachment,
          ),
        );
      },
    );
  }
}

/// A failure with nowhere else to go, or a wait counting down, above the
/// composer.
class _Banner extends StatelessWidget {
  final NexoraAiProvider provider;

  const _Banner({required this.provider});

  @override
  Widget build(BuildContext context) {
    final error = provider.error;
    final retryAt = provider.retryAt;
    final left = retryAt == null
        ? 0
        : (retryAt.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    final text = [
      ?error,
      if (left > 0) 'You can try again in ${nexoraAiFormatWait(left)}.',
    ].join(' ');

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: text.isEmpty
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 2),
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              decoration: BoxDecoration(
                color: AppTheme.dangerColor.withAlpha(24),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.dangerColor.withAlpha(70)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: AppTheme.dangerColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.dangerColorActive,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Dismiss',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    onPressed: provider.clearError,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
    );
  }
}

/// A new chat: what the assistant is, and a few things to ask it.
class _EmptyState extends StatefulWidget {
  final ValueChanged<String> onSuggestion;

  const _EmptyState({super.key, required this.onSuggestion});

  @override
  State<_EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<_EmptyState>
    with SingleTickerProviderStateMixin {
  static const _suggestions = [
    (
      icon: Icons.event_available_outlined,
      text: 'How many leave days do I have left?',
    ),
    (
      icon: Icons.schedule_rounded,
      text: 'What are my attendance hours this month?',
    ),
    (icon: Icons.fact_check_outlined, text: 'What is waiting for my approval?'),
    (icon: Icons.description_outlined, text: 'Summarise this document for me'),
  ];

  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        Center(
          child: AnimatedBuilder(
            animation: _glow,
            builder: (context, child) => Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withAlpha(
                      (40 + 50 * _glow.value).round(),
                    ),
                    blurRadius: 24 + 16 * _glow.value,
                    spreadRadius: 2 + 4 * _glow.value,
                  ),
                ],
              ),
              child: child,
            ),
            child: const NexoraAiAvatar(size: 72),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Meet Nexora AI',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Your assistant inside Nexora. Ask about your leave, attendance, payroll '
          'or the documents you work with, in plain language.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 24),
        for (var i = 0; i < _suggestions.length; i++)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 350 + 90 * i),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, 12 * (1 - t)),
                child: child,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => widget.onSuggestion(_suggestions[i].text),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: scheme.outlineVariant.withAlpha(120),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _suggestions[i].icon,
                          size: 20,
                          color: AppTheme.primaryColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _suggestions[i].text,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.textTheme.bodyMedium?.color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.north_west_rounded,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          'Nexora AI can make mistakes. It always asks before changing anything.',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
