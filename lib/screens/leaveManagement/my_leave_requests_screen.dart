import 'package:material_ui/material_ui.dart';

import '../../routes/app_routes.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../app_shell.dart';
import 'my_leave_balance_tab.dart';
import 'my_leave_requests_list_tab.dart';

/// My Leave Requests: the signed-in employee's own leave requests ("My
/// Requests") and their leave balances ("Leave Balance").
///
/// Each tab is an independent body with its own permissions and state, hosted
/// in its own nested `Scaffold` — same shape as the Overtime screen.
class MyLeaveRequestsScreen extends StatefulWidget {
  const MyLeaveRequestsScreen({super.key});

  @override
  State<MyLeaveRequestsScreen> createState() => _MyLeaveRequestsScreenState();
}

class _MyLeaveRequestsScreenState extends State<MyLeaveRequestsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      currentRoute: AppRoutes.myLeaveRequests,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            title: 'My Leave Requests',
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(
                    title: 'My Requests',
                    icon: Icons.event_note_outlined,
                  ),
                  TabHeader(
                    title: 'Leave Balance',
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: const [MyLeaveRequestsListTab(), MyLeaveBalanceTab()],
        ),
      ),
    );
  }
}
