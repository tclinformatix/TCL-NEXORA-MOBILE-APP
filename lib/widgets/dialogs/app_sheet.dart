import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/breakpoints.dart';

/// Tells the content of a modal opened by [showAppSheet] whether it is shown
/// as a centred dialog (wide windows) or as a bottom sheet (phones).
class AppSheetScope extends InheritedWidget {
  final bool isDialog;

  const AppSheetScope({
    super.key,
    required this.isDialog,
    required super.child,
  });

  /// True when the nearest [showAppSheet] modal is a dialog; false for a
  /// sheet, or outside any [showAppSheet] modal.
  static bool isDialogOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppSheetScope>()?.isDialog ??
      false;

  @override
  bool updateShouldNotify(AppSheetScope oldWidget) =>
      isDialog != oldWidget.isDialog;
}

/// The share of the window's height a sheet shown as a dialog may take.
const double kAppSheetDialogMaxHeightFactor = 0.9;

/// Opens [builder] the way the window suits: a bottom sheet on a phone-sized
/// window (or with [forceSheet]), a centred dialog at most [maxWidth] wide and
/// 90% of the window high on anything wider.
///
/// Takes the same arguments as [showModalBottomSheet], so callers move over by
/// renaming the call. `isScrollControlled` and `useSafeArea` default to true,
/// the app's house style. Arguments that only mean something to a sheet
/// (`enableDrag`, `showDragHandle`, `shape`, `scrollControlDisabledMaxHeightRatio`)
/// are ignored by the dialog. The dialog always takes focus, whatever
/// `requestFocus` says, so the keyboard (Esc, Tab) reaches it.
///
/// Use [forceSheet] for content that only works as a sheet: a
/// [DraggableScrollableSheet], or a menu tied to where the user touched.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool forceSheet = false,
  double maxWidth = kDialogMaxWidth,
  bool useSafeArea = true,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool? requestFocus,
  bool useRootNavigator = false,
  Color? backgroundColor,
  Color? barrierColor,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  double scrollControlDisabledMaxHeightRatio = 9.0 / 16.0,
  RouteSettings? routeSettings,
}) {
  if (forceSheet || context.isCompact) {
    return showModalBottomSheet<T>(
      context: context,
      builder: (sheetContext) =>
          AppSheetScope(isDialog: false, child: Builder(builder: builder)),
      useSafeArea: useSafeArea,
      isScrollControlled: isScrollControlled,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      requestFocus: requestFocus,
      useRootNavigator: useRootNavigator,
      backgroundColor: backgroundColor,
      barrierColor: barrierColor,
      shape: shape,
      clipBehavior: clipBehavior,
      constraints: constraints,
      scrollControlDisabledMaxHeightRatio: scrollControlDisabledMaxHeightRatio,
      routeSettings: routeSettings,
    );
  }

  return showDialog<T>(
    context: context,
    barrierDismissible: isDismissible,
    barrierColor: barrierColor,
    useSafeArea: useSafeArea,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    builder: (dialogContext) {
      final sheetTheme = Theme.of(dialogContext).bottomSheetTheme;
      final windowHeight = MediaQuery.sizeOf(dialogContext).height;
      return AppSheetScope(
        isDialog: true,
        child: Dialog(
          insetPadding: const EdgeInsets.all(24),
          clipBehavior: clipBehavior ?? Clip.antiAlias,
          // The sheet's colour, so content and its headers look the same in
          // both modes.
          backgroundColor:
              backgroundColor ??
              sheetTheme.modalBackgroundColor ??
              sheetTheme.backgroundColor,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(
                maxWidth,
                constraints?.maxWidth ?? double.infinity,
              ),
              maxHeight: math.min(
                windowHeight * kAppSheetDialogMaxHeightFactor,
                constraints?.maxHeight ?? double.infinity,
              ),
            ),
            child: Builder(builder: builder),
          ),
        ),
      );
    },
  );
}

/// The [CustomScrollView] of a form opened by [showAppSheet]. As a dialog it
/// shrink-wraps, so a short form is as tall as its fields rather than 90% of
/// the window; as a sheet, or with a long form, it scrolls as before.
///
/// Not for slivers that fill what is left of the viewport
/// ([SliverFillRemaining], [SliverFillViewport]): a shrink-wrapped viewport
/// has no remaining space to fill. Keep a [CustomScrollView] for those.
class AppSheetScrollView extends StatelessWidget {
  final List<Widget> slivers;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  const AppSheetScrollView({
    super.key,
    required this.slivers,
    this.controller,
    this.physics,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: controller,
      physics: physics,
      keyboardDismissBehavior: keyboardDismissBehavior,
      shrinkWrap: AppSheetScope.isDialogOf(context),
      slivers: slivers,
    );
  }
}
