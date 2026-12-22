import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import '../general/modal_header_sliver_app_bar.dart';

/// Lets anything inside the signatory modal close the whole modal - which a
/// plain `Navigator.pop` cannot, because the modal runs its own navigator (the
/// chain and its history are pages of it) and `pop` would only leave a page.
class SignatoryModalScope extends InheritedWidget {
  final VoidCallback close;

  const SignatoryModalScope({
    super.key,
    required this.close,
    required super.child,
  });

  /// Closes the enclosing modal; null outside one.
  static VoidCallback? closeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SignatoryModalScope>()?.close;

  @override
  bool updateShouldNotify(SignatoryModalScope oldWidget) => false;
}

/// Opens the signatory modal: a bottom sheet with one fixed header and, under
/// it, a small navigator of its own that starts at [firstPage].
///
/// The signatory chain and its history are two pages of one modal rather than
/// two modals stacked: pushing a page slides the history over the chain, and
/// back returns to it. The header belongs to the sheet, not to a page, so its
/// close button always closes the *whole* modal - from the chain or from the
/// history - and its title follows the page on show.
Future<void> showSignatorySheet(BuildContext context, WidgetBuilder firstPage) {
  return showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (sheetContext) => _SignatorySheet(
      firstPage: firstPage,
      close: () => Navigator.of(sheetContext).pop(),
    ),
  );
}

/// How many pages sit above the first one in the modal's navigator, so the
/// header can tell the chain (0) from a page pushed over it.
class _DepthObserver extends NavigatorObserver {
  final ValueNotifier<int> depth;

  _DepthObserver(this.depth);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) depth.value++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (depth.value > 0) depth.value--;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (depth.value > 0) depth.value--;
  }
}

class _SignatorySheet extends StatefulWidget {
  final WidgetBuilder firstPage;
  final VoidCallback close;

  const _SignatorySheet({required this.firstPage, required this.close});

  @override
  State<_SignatorySheet> createState() => _SignatorySheetState();
}

class _SignatorySheetState extends State<_SignatorySheet> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<int> _depth = ValueNotifier<int>(0);
  late final _DepthObserver _observer = _DepthObserver(_depth);

  @override
  void dispose() {
    _depth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SignatoryModalScope(
      close: widget.close,
      child: Material(
        color: signatoryModalBackground(context),
        shape: Theme.of(context).bottomSheetTheme.shape,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              sliver: ValueListenableBuilder<int>(
                valueListenable: _depth,
                builder: (context, depth, _) => ModalHeaderSliverAppBar(
                  icon: depth == 0
                      ? Icons.groups_rounded
                      : Icons.history_rounded,
                  title: depth == 0
                      ? 'Signatory Approval'
                      : 'Signatory Approval History',
                  onClose: widget.close,
                ),
              ),
            ),
            SliverFillRemaining(
              // The system back button reaches the app's own navigator first,
              // so hand it to this one while it has a page to leave.
              child: NavigatorPopHandler(
                onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
                child: Navigator(
                  key: _navigatorKey,
                  observers: [_observer],
                  onGenerateRoute: (_) =>
                      MaterialPageRoute<void>(builder: widget.firstPage),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The header row of a page in the signatory modal: [title] with an optional
/// [chip] beside it, the page's own [actionButton], and the close button.
class SignatoryModalHeader extends StatelessWidget {
  final Widget title;
  final Widget? chip;
  final Widget? actionButton;

  /// Replaces the icon, e.g. with a back button on a page that was pushed.
  final Widget? leading;

  final Widget? trailing;

  const SignatoryModalHeader({
    super.key,
    required this.title,
    this.chip,
    this.actionButton,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Row(
          children: [
            if (leading != null) ...[
              leading!,
              SizedBox(width: leading is! IconButton ? 12 : 4),
            ],
            Expanded(
              child: DefaultTextStyle(
                style: Theme.of(context).textTheme.bodyMedium!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                child: title,
              ),
            ),
            if (actionButton != null) ...[
              const SizedBox(width: 8),
              actionButton!,
            ],
          ],
        ),
        if (chip != null || trailing != null) ...[
          Row(
            children: [
              if (chip != null) ...[chip!],
              const Spacer(),
              if (trailing != null) ...[trailing!],
            ],
          ),
        ],
      ],
    );
  }
}

/// The background every page of the modal paints, so a page sliding over
/// another covers it instead of showing it through.
Color signatoryModalBackground(BuildContext context) =>
    Theme.of(context).bottomSheetTheme.modalBackgroundColor ??
    Theme.of(context).colorScheme.surface;
