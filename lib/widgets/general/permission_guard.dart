import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/user_model.dart';
import '../../providers/authProviders/auth_provider.dart';
import '../../providers/permissions_provider.dart';
import '../../utils/permission_registry.dart';

class PermissionGuard extends StatefulWidget {
  final String feature;
  final String? action;
  final List<String>? actions;
  final Widget child;
  final Widget? unauthorized;
  final Widget? loading;
  final bool requireAll;
  final bool forceRefresh;

  const PermissionGuard({
    super.key,
    required this.feature,
    this.action,
    this.actions,
    required this.child,
    this.unauthorized,
    this.loading,
    this.requireAll = true,
    this.forceRefresh = false,
  });

  @override
  State<PermissionGuard> createState() => _PermissionGuardState();
}

class _PermissionGuardState extends State<PermissionGuard> {
  bool _loading = true;
  bool _allowed = false;
  String? _error;

  String? _resolveCompanyId(User? user) {
    final cid = user?.companyId;
    if (cid == null) return null;
    return cid.toString();
  }

  List<String> _resolveActions() {
    if (widget.actions != null && widget.actions!.isNotEmpty) {
      return widget.actions!;
    }
    if (widget.action != null && widget.action!.isNotEmpty) {
      return <String>[widget.action!];
    }
    return <String>[PermissionAction.view];
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_check);
  }

  Future<void> _check() async {
    try {
      final auth = context.read<AuthProvider>();
      final permissions = context.read<PermissionsProvider>();

      final user = auth.currentUser;
      final userId = user?.username;
      final isSuperUser = user?.isSuperUser ?? false;

      if (userId == null || userId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _allowed = false;
          _error = 'Missing user';
        });
        return;
      }

      if (isSuperUser) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _allowed = true;
          _error = null;
        });
        return;
      }

      final companyId = _resolveCompanyId(user);
      final actions = _resolveActions();

      final bool allowed;
      if (actions.length == 1) {
        allowed = await permissions.checkPermission(
          feature: widget.feature,
          action: actions.first,
          userId: userId,
          companyId: companyId,
          forceRefresh: widget.forceRefresh,
        );
      } else {
        if (widget.requireAll) {
          allowed = await permissions.hasAllPermissions(
            feature: widget.feature,
            actions: actions,
            userId: userId,
            companyId: companyId,
            forceRefresh: widget.forceRefresh,
          );
        } else {
          final results = await permissions.bulkCheckPermissions(
            requests: actions.map((a) => PermissionCheckRequest(widget.feature, a)).toList(growable: false),
            userId: userId,
            companyId: companyId,
            forceRefresh: widget.forceRefresh,
          );
          allowed = results.any((r) => r.allowed);
        }
      }

      if (!mounted) return;
      setState(() {
        _loading = false;
        _allowed = allowed;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _allowed = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(featurePriorities.containsKey(widget.feature) ? featurePriorities[widget.feature]['label'] as String : widget.feature),
      ),
      body: Center(
        child: _loading
          ? widget.loading ?? const Center(child: CircularProgressIndicator())
          : _allowed
          ? widget.child
          : widget.unauthorized != null
          ? widget.unauthorized!
          : Text(_error ?? 'You do not have permission to access this screen.'),
      ),
    );
  }
}
