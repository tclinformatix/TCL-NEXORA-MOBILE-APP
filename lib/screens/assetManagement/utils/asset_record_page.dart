import 'package:material_ui/material_ui.dart';

import '../../../models/permission_models.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/custom_sliver_app_bar.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'asset_setup_widgets.dart';

const assetCardMargin = EdgeInsets.fromLTRB(16, 0, 16, 12);

String assetOrDash(String? value) =>
    value == null || value.isEmpty ? '—' : value;

/// A chip as the value of an [InfoRow], against the right edge.
Widget assetChipValue(String label, Color color) => Expanded(
  child: Align(
    alignment: Alignment.centerRight,
    child: GenericChip(label: label, color: color),
  ),
);

/// A card holding a paragraph.
class AssetTextCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String text;

  const AssetTextCard({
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
      margin: assetCardMargin,
      icon: icon,
      color: Colors.blueGrey,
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

/// A details page that is one column of cards: it waits for the permission
/// check and the record, then shows [cards] under an app bar.
class AssetRecordPage extends StatelessWidget {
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

  const AssetRecordPage({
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

  Widget get _backButton => IconButton(
    tooltip: 'Back',
    onPressed: onBack,
    icon: const Icon(Icons.arrow_back_ios_new_rounded),
  );

  /// The page before there is a record to show.
  Widget _plain(Widget body) => Scaffold(
    appBar: AppBar(leading: _backButton, title: Text(fallbackTitle)),
    body: SafeArea(child: body),
  );

  @override
  Widget build(BuildContext context) {
    const skeleton = GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
    final checking =
        permissionStatus == DataUiStatus.initial ||
        permissionStatus == DataUiStatus.loading;
    final loadedTitle = title;

    // A refresh re-checks permissions; keep a shown record on screen.
    if (checking && loadedTitle == null) return _plain(skeleton);
    if (!checking && !canView) {
      return _plain(
        Center(child: NoPermissionDialog(requiredPermission: viewPermission)),
      );
    }
    if (loadedTitle == null) {
      if (status != DataUiStatus.error) return _plain(skeleton);
      return _plain(
        Center(
          child: AssetMessage(
            icon: Icons.error_outline_rounded,
            text: error!,
            onRetry: onRetry,
          ),
        ),
      );
    }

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
                leading: _backButton,
                title: loadedTitle,
                subtitle: subtitle,
                actions: appBarActions,
              ),
              assetCardsSliver(cards),
            ],
          ),
        ),
      ),
    );
  }
}
