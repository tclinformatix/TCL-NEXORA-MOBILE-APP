import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissions_provider.dart';
import '../../routes/app_navigation.dart';

/// Rebuilds a screen from scratch when a permission it asked about changes
/// while it is open, so it checks again and shows what is now allowed.
///
/// Screens read their permissions as they open and keep the answers, which is
/// why they are opened afresh rather than patched. A change that touches
/// nothing the screen asked about leaves it alone, and while a sheet or dialog
/// is open over it the reload waits for that to close, so what is being typed
/// there isn't lost. The list filters come back as they do on back navigation.
class PermissionReload extends StatefulWidget {
  final WidgetBuilder builder;

  const PermissionReload({super.key, required this.builder});

  /// Opens the screen around [context] afresh, to ask again for what it was
  /// refused or could not find out. Null where no such screen is.
  static VoidCallback? reloaderOf(BuildContext context) =>
      context.findAncestorStateOfType<_PermissionReloadState>()?._reload;

  @override
  State<PermissionReload> createState() => _PermissionReloadState();
}

class _PermissionReloadState extends State<PermissionReload> {
  PermissionsProvider? _permissions;
  int _revision = 0;
  int _mark = 0;
  int _generation = 0;
  bool _due = false;

  @override
  void initState() {
    super.initState();
    final permissions = context.read<PermissionsProvider?>();
    if (permissions == null) return;
    _permissions = permissions..addListener(_onPermissions);
    _revision = permissions.revision;
    _mark = permissions.queryMark;
  }

  void _onPermissions() {
    final permissions = _permissions!;
    if (permissions.revision == _revision) return;
    _revision = permissions.revision;
    if (!permissions.changeAffects(_mark) || !mounted) return;
    setState(() => _due = true);
  }

  void _reload() {
    if (mounted) setState(() => _due = true);
  }

  @override
  void dispose() {
    _permissions?.removeListener(_onPermissions);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Depending on the route rebuilds this when it comes back on top.
    final route = ModalRoute.of(context);
    if (_due && (route?.isCurrent ?? true)) {
      _due = false;
      _generation++;
      _mark = _permissions?.queryMark ?? 0;
      final name = route?.settings.name;
      if (name != null) AppNavigation.keepStateForReload(name);
    }
    return KeyedSubtree(
      key: ValueKey(_generation),
      child: Builder(builder: widget.builder),
    );
  }
}
