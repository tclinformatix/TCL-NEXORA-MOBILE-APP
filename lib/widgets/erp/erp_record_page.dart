import 'package:material_ui/material_ui.dart';

import '../../theme/app_status_colors.dart';
import '../../models/permission_models.dart';
import '../../utils/common_primitives.dart';
import '../cards/info_card.dart';
import '../general/chips.dart';
import '../general/custom_sliver_app_bar.dart';
import '../general/no_permission.dart';
import '../loaders/skeleton/generic_skeleton_loaders.dart';
import 'erp_widgets.dart';

const erpCardMargin = EdgeInsets.fromLTRB(16, 0, 16, 12);

String erpOrDash(String? value) => value == null || value.isEmpty ? '—' : value;

/// A chip as the value of an [InfoRow], against the right edge.
Widget erpChipValue(String label, Color color) => Expanded(
  child: Align(
    alignment: Alignment.centerRight,
    child: GenericChip(label: label, color: color),
  ),
);

/// A value that leads to the record it names.
Widget erpLinkValue(
  String label, {
  required String tooltip,
  required VoidCallback onTap,
}) => Expanded(
  child: Align(
    alignment: Alignment.centerRight,
    child: Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: Builder(
          builder: (context) {
            final color = context.statusColors.text(StatusTone.accent);
            return Text(
              label,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
                decorationColor: color,
              ),
            );
          },
        ),
      ),
    ),
  ),
);

/// A card holding a paragraph.
class ErpTextCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String text;

  const ErpTextCard({
    super.key,
    required this.title,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final written = text.trim().isNotEmpty;
    return InfoCardDetailed(
      margin: erpCardMargin,
      icon: icon,
      color: AppStatusColors.base(StatusTone.neutral),
      title: title,
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: double.infinity,
            child: Text(
              written ? text : 'None given.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: written ? null : theme.textTheme.labelLarge?.color,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What a details page shows until there is a record to put in it: the
/// skeleton while permissions or the record load, the no-permission notice, or
/// the load's error with a retry. Null once [hasRecord] and the user may view.
Widget? erpRecordGuard({
  required String fallbackTitle,
  required bool hasRecord,
  required DataUiStatus permissionStatus,
  required bool canView,
  required PermissionCheckRequest viewPermission,
  required DataUiStatus status,
  required String? error,
  required VoidCallback onRetry,
  required VoidCallback onBack,
}) {
  const skeleton = GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
  final checking =
      permissionStatus == DataUiStatus.initial ||
      permissionStatus == DataUiStatus.loading;

  Widget plain(Widget body) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Back',
        onPressed: onBack,
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
      ),
      title: Text(fallbackTitle),
    ),
    body: SafeArea(child: body),
  );

  // A refresh re-checks permissions; keep a shown record on screen.
  if (checking && !hasRecord) return plain(skeleton);
  if (!checking && !canView) {
    return plain(
      Center(child: NoPermissionDialog(requiredPermission: viewPermission)),
    );
  }
  if (!hasRecord) {
    if (status != DataUiStatus.error) return plain(skeleton);
    return plain(
      Center(
        child: ErpMessage(
          icon: Icons.error_outline_rounded,
          text: error ?? 'Something went wrong.',
          onRetry: onRetry,
        ),
      ),
    );
  }
  return null;
}

/// A back button for a details page's app bar.
Widget erpBackButton(VoidCallback onBack) => IconButton(
  tooltip: 'Back',
  onPressed: onBack,
  icon: const Icon(Icons.arrow_back_ios_new_rounded),
);

/// A details page that is one column of cards: it waits for the permission
/// check and the record, then shows [cards] under an app bar.
class ErpRecordPage extends StatelessWidget {
  /// The app bar's title before there is a record.
  final String fallbackTitle;

  /// Null until the record has loaded.
  final String? title;
  final String? subtitle;

  final DataUiStatus permissionStatus;
  final bool canView;
  final PermissionCheckRequest viewPermission;
  final DataUiStatus status;
  final String? error;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;
  final VoidCallback onBack;
  final List<Widget> appBarActions;
  final Widget? fab;
  final List<Widget> cards;

  const ErpRecordPage({
    super.key,
    required this.fallbackTitle,
    required this.title,
    this.subtitle,
    required this.permissionStatus,
    required this.canView,
    required this.viewPermission,
    required this.status,
    required this.error,
    required this.onRetry,
    required this.onRefresh,
    required this.onBack,
    this.appBarActions = const [],
    this.fab,
    required this.cards,
  });

  @override
  Widget build(BuildContext context) {
    final loadedTitle = title;
    final guard = erpRecordGuard(
      fallbackTitle: fallbackTitle,
      hasRecord: loadedTitle != null,
      permissionStatus: permissionStatus,
      canView: canView,
      viewPermission: viewPermission,
      status: status,
      error: error,
      onRetry: onRetry,
      onBack: onBack,
    );
    if (guard != null || loadedTitle == null) return guard!;

    return Scaffold(
      floatingActionButton: fab,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: erpBackButton(onBack),
                title: loadedTitle,
                subtitle: subtitle,
                actions: appBarActions,
              ),
              erpCardsSliver(cards),
            ],
          ),
        ),
      ),
    );
  }
}
