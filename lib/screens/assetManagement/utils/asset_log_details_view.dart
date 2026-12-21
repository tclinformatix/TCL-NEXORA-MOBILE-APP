import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/permission_models.dart';
import '../../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/erp/erp_record_page.dart';
import '../../../widgets/erp/erp_widgets.dart';

/// The page of one asset log or plan: its cards, and a button for the audit
/// history, one for editing and one for deleting, as the user may use them.
/// [P] is the provider above it.
class AssetLogDetailsView<P extends AssetLogDetailsProvider<T>, T>
    extends StatefulWidget {
  /// The app bar's title before the record has loaded, such as "Fuel Log".
  final String fallbackTitle;

  /// What to call it in the confirmation, such as "fuel log".
  final String noun;

  final String Function(T record) title;
  final String Function(T record) subtitle;

  /// The audit history's endpoint for the record.
  final String Function(T record) historyEndpoint;

  /// Opens the form, which saves through [onSave].
  final void Function(BuildContext context, P provider, T record) onEdit;

  /// What the delete confirmation asks.
  final String Function(T record) deletePrompt;

  final List<Widget> Function(T record) cards;

  const AssetLogDetailsView({
    super.key,
    required this.fallbackTitle,
    required this.noun,
    required this.title,
    required this.subtitle,
    required this.historyEndpoint,
    required this.onEdit,
    required this.deletePrompt,
    required this.cards,
  });

  @override
  State<AssetLogDetailsView<P, T>> createState() =>
      _AssetLogDetailsViewState<P, T>();
}

class _AssetLogDetailsViewState<P extends AssetLogDetailsProvider<T>, T>
    extends State<AssetLogDetailsView<P, T>> {
  late final P _provider = context.read<P>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  Future<void> _delete(T record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete ${_title(widget.noun)}',
      subtitle: widget.deletePrompt(record),
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete() && mounted) _back();
  }

  void _history(T record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: widget.historyEndpoint(record),
    title: '${_title(widget.noun)} History',
    name: widget.title(record),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();
    final record = provider.record;

    return ErpRecordPage(
      fallbackTitle: widget.fallbackTitle,
      title: record == null ? null : widget.title(record),
      subtitle: record == null ? null : widget.subtitle(record),
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        provider.feature,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      fab: record == null
          ? null
          : erpFab([
              if (provider.canViewHistory)
                ActionButton(
                  icon: Icons.history_rounded,
                  color: AppTheme.secondaryColor,
                  tooltip: 'Audit History',
                  onPressed: () => _history(record),
                ),
              if (provider.canEdit)
                ActionButton(
                  icon: Icons.edit_rounded,
                  color: AppTheme.primaryColor,
                  tooltip: 'Edit ${_title(widget.noun)}',
                  onPressed: () => widget.onEdit(context, provider, record),
                ),
              if (provider.canDelete)
                ActionButton(
                  icon: Icons.delete_rounded,
                  color: AppTheme.dangerColor,
                  tooltip: 'Delete ${_title(widget.noun)}',
                  onPressed: () => _delete(record),
                ),
            ]),
      cards: record == null ? const [] : widget.cards(record),
    );
  }
}

/// "fuel log" as "Fuel Log".
String _title(String text) => text
    .split(' ')
    .map(
      (word) =>
          word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}',
    )
    .join(' ');
