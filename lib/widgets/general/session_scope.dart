import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';

import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../routes/notification_link_router.dart';
import '../../screens/payroll/payroll_disbursement_handoff.dart';
import '../../screens/shell/shell_nav_state.dart';
import '../../services/push/push_service.dart';

/// Holds everything that belongs to one signed-in session.
///
/// [restart] throws the whole of [child] away and builds it again: every
/// provider is disposed and created anew, and the app starts at the splash on a
/// new navigator. Providers outlive screens, so without this one account's data
/// is still there when the next one signs in. A new provider needs no logout
/// code of its own.
///
/// Whatever should survive a sign-out (device preferences, device services) is
/// created outside [child] and handed in with `.value`. Whatever holds session
/// data outside the widget tree (a static) has to be cleared in [restart].
class SessionScope extends StatelessWidget {
  final Widget child;

  const SessionScope({super.key, required this.child});

  static final ValueNotifier<int> _session = ValueNotifier<int>(0);

  /// Ends the current session: on sign-out, chosen or forced.
  static void restart() {
    AppNavigation.reset();
    PayrollDisbursementHandoff.clear();
    ShellNavState.instance.clearSession();
    // The previous account's notifications, and a tap on one that was waiting
    // for a session, are not for whoever signs in next.
    NotificationLinkRouter.clearPending();
    unawaited(PushService.current?.clearDelivered());
    toastification.dismissAll(delayForAnimation: false);
    // The old navigator must not be carried over with its screens.
    AppRoutes.navigatorKey = GlobalKey<NavigatorState>();
    _session.value++;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: _session,
    builder: (context, session, _) =>
        KeyedSubtree(key: ValueKey(session), child: child),
  );
}
