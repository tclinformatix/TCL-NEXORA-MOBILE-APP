import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/authProviders/auth_provider.dart';
import '../../providers/permissions_provider.dart';
import '../../services/api_service.dart';
import '../../services/permission_version_socket.dart';

/// Keeps the permission socket open while someone is signed in and the app is
/// in front, and hands what it hears to [PermissionsProvider].
///
/// In the background the socket is closed (the system would kill it anyway);
/// the server sends its version again on reconnecting, so nothing is missed.
/// A superuser may do everything, so they get no socket.
class PermissionSync extends StatefulWidget {
  final Widget child;

  /// Lets a test supply its own socket.
  final PermissionVersionSocket Function(BuildContext context)? socket;

  const PermissionSync({super.key, required this.child, this.socket});

  @override
  State<PermissionSync> createState() => _PermissionSyncState();
}

class _PermissionSyncState extends State<PermissionSync>
    with WidgetsBindingObserver {
  late final AuthProvider _auth;
  late final PermissionsProvider _permissions;
  late final PermissionVersionSocket _socket;

  bool _inFront = true;
  String? _connectedFor;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    _permissions = context.read<PermissionsProvider>();
    _socket =
        widget.socket?.call(context) ??
        PermissionVersionSocket.of(context.read<ApiService>());
    _socket
      ..onVersion = _permissions.applyPermissionVersion
      ..onDisconnected = _permissions.endLiveSync;
    _auth.addListener(_sync);
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` and `hidden` are passing states (the notification shade, a
    // permission prompt); only a real trip to the background closes it.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _inFront = false;
    } else if (state == AppLifecycleState.resumed) {
      _inFront = true;
    }
    _sync();
  }

  void _sync() {
    final user = _auth.currentUser;
    final account =
        _auth.isAuthenticated && user != null && user.isSuperUser != true
        ? user.username
        : null;
    // A different account needs a connection of its own.
    if (_connectedFor != null && _connectedFor != account) _socket.stop();
    _connectedFor = account;
    if (account != null && _inFront) {
      _socket.start();
    } else {
      _socket.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_sync);
    _socket
      ..onVersion = null
      ..onDisconnected = null
      ..stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
