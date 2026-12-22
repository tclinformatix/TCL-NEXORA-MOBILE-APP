import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../models/notifications/notification_models.dart';
import '../../providers/notificationProviders/notifications_provider.dart';
import '../../routes/app_routes.dart';
import '../../routes/notification_link_router.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/show_toast_message.dart';
import '../app_shell.dart';
import '../dashboards/utils/workspace_widgets.dart';
import 'notification_widgets.dart';
import '../../utils/date_formats.dart';

/// Every notification the signed-in user has been sent, newest first, as on the
/// web's bell and notifications page: All or just the Unread, grouped by day.
/// Tapping one marks it read and opens the page it is about.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationFilter _filter = NotificationFilter.all;
  final _startController = TextEditingController();
  final _endController = TextEditingController();

  /// How close to the end the reader gets before the next page is asked for.
  static const double _prefetchExtent = 400;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  /// Narrows both lists to [range] and reads the one on screen again.
  void _applyRange(NotificationRange range) {
    final provider = context.read<NotificationsProvider>();
    provider.setRange(range);
    unawaited(provider.load(_filter));
  }

  Future<void> _pickStart(NotificationsProvider provider) async {
    final range = provider.range;
    final today = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: range.start ?? range.end ?? today,
      firstDate: DateTime(2000),
      lastDate: range.end ?? today,
    );
    if (picked != null && mounted) {
      _applyRange(range.copyWith(start: picked));
    }
  }

  Future<void> _pickEnd(NotificationsProvider provider) async {
    final range = provider.range;
    final today = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: range.end ?? today,
      firstDate: range.start ?? DateTime(2000),
      lastDate: today,
    );
    if (picked != null && mounted) {
      _applyRange(range.copyWith(end: picked));
    }
  }

  void _refresh() {
    if (!mounted) return;
    final provider = context.read<NotificationsProvider>();
    // What was loaded before stays on screen while it is read again.
    unawaited(provider.load(_filter, silent: true));
    unawaited(provider.loadUnreadCount());
  }

  void _select(NotificationFilter filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
    final provider = context.read<NotificationsProvider>();
    unawaited(
      provider.load(
        filter,
        silent: provider.feed(filter).status != DataUiStatus.initial,
      ),
    );
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < _prefetchExtent) {
      unawaited(context.read<NotificationsProvider>().loadMore(_filter));
    }
    return false;
  }

  Future<void> _open(AppNotification item) async {
    final provider = context.read<NotificationsProvider>();
    if (!item.read) {
      unawaited(
        provider.markRead(item).then((done) {
          if (!done) {
            CustomToast.showToast(
              'Could not mark the notification as read.',
              type: ToastType.error,
            );
          }
        }),
      );
    }
    if (!item.hasLink) return;
    // A link the app has no page for opens the not-found screen; this is only
    // a file nothing can save right now.
    if (!NotificationLinkRouter.openLink(item.link)) {
      CustomToast.showToast(
        'This notification could not be opened.',
        type: ToastType.error,
      );
    }
  }

  Future<void> _markAllRead() async {
    final done = await context.read<NotificationsProvider>().markAllRead();
    if (!done && mounted) {
      CustomToast.showToast(
        'Could not mark the notifications as read.',
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationsProvider>();
    final unread = provider.unreadCount;
    // The segments grow with the text, and the bar they sit in with them.
    final textScale = MediaQuery.textScalerOf(context).scale(
        Theme.of(context).textTheme.bodyMedium!.fontSize!);
    // final control = math.max(
    //   36.0,
    //   fontSizeRatio*36
    //   // MediaQuery.textScalerOf(context).scale(16) + 24,
    // );
    final control = textScale + 38;
    final fontSizeRatio = textScale/16;
    final extraHeight = fontSizeRatio < 1 ? -0.28
        : fontSizeRatio >= 1 && fontSizeRatio < 1.1 ? 0
        : fontSizeRatio >= 1.1 && fontSizeRatio < 1.2 ? 0.8
        : fontSizeRatio >= 1.2 && fontSizeRatio < 1.3 ? 1.55
        : fontSizeRatio >= 1.3 && fontSizeRatio < 1.5 ? 2.6
        : fontSizeRatio >= 1.5 && fontSizeRatio < 1.7 ? 2.4
        : fontSizeRatio >= 1.7 && fontSizeRatio < 1.9 ? 3.3 : 4;

    return AppShell(
      currentRoute: AppRoutes.notifications,
      endDrawer: _buildFilters(),
      child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            title: 'Notifications',
            actions: [
              IconButton(
                tooltip: 'Filters',
                onPressed: () => Scaffold.of(context).openEndDrawer(),
                icon: Badge(
                  isLabelVisible: provider.range.count > 0,
                  label: Text('${provider.range.count}'),
                  child: const Icon(Icons.filter_alt_rounded),
                ),
              ),
              IconButton(
                tooltip: 'Mark all as read',
                onPressed: unread > 0 ? _markAllRead : null,
                icon: const Icon(Icons.done_all_rounded),
              ),
            ],
            appBarBottomWidget: PreferredSize(
              preferredSize: Size.fromHeight(control + fontSizeRatio + extraHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<NotificationFilter>(
                    groupValue: _filter,
                    onValueChanged: (filter) {
                      if (filter != null) _select(filter);
                    },
                    children: {
                      NotificationFilter.all: const _SegmentLabel('All'),
                      NotificationFilter.unread: _SegmentLabel(
                        unread > 0
                            ? 'Unread (${unread > 99 ? '99+' : unread})'
                            : 'Unread',
                      ),
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
        body: SafeArea(top: false, child: _body(provider)),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<NotificationsProvider>(
          builder: (context, provider, child) {
            final range = provider.range;
            _startController.text = range.start == null
                ? ''
                : dateFormat('dd/MM/yyyy').format(range.start!);
            _endController.text = range.end == null
                ? ''
                : dateFormat('dd/MM/yyyy').format(range.end!);
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: DataUiStatus.loaded,
              onReset: () => _applyRange(NotificationRange()),
              children: [
                _dateField(
                  controller: _startController,
                  label: 'Start Date',
                  width: width,
                  onTap: () => _pickStart(provider),
                  onClear: range.start == null
                      ? null
                      : () => _applyRange(range.copyWith(clearStart: true)),
                ),
                _dateField(
                  controller: _endController,
                  label: 'End Date',
                  width: width,
                  onTap: () => _pickEnd(provider),
                  onClear: range.end == null
                      ? null
                      : () => _applyRange(range.copyWith(clearEnd: true)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _dateField({
    required TextEditingController controller,
    required String label,
    required double width,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return SizedBox(
      width: width,
      child: CustomTextFormField(
        controller: controller,
        label: label,
        hint: 'Select $label',
        isReadOnly: true,
        isDense: true,
        onTap: onTap,
        suffix: onClear == null
            ? const Icon(Icons.calendar_today_outlined, size: 18)
            : IconButton(
                tooltip: 'Clear $label',
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
      ),
    );
  }

  Widget _body(NotificationsProvider provider) {
    final feed = provider.feed(_filter);
    switch (feed.status) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        if (feed.items.isEmpty) return const _Skeleton();
      case DataUiStatus.error:
        if (feed.items.isEmpty) {
          return _Centered(
            child: SectionError(
              message: feed.error ?? 'Failed to load notifications',
              onRetry: () => provider.load(_filter),
            ),
          );
        }
      case DataUiStatus.empty:
        return RefreshIndicator(
          onRefresh: () => provider.load(_filter, silent: true),
          child: _Empty(
            unreadOnly: _filter == NotificationFilter.unread,
            filtered: !provider.range.isEmpty,
          ),
        );
      case DataUiStatus.loaded:
        break;
    }

    final now = DateTime.now();
    final rows = <Widget>[];
    String? day;
    for (final item in feed.items) {
      final label = notificationDayLabel(item.createdAt, now);
      if (label != day) {
        day = label;
        rows.add(NotificationDayHeader(label));
      }
      rows.add(
        NotificationTile(
          key: ValueKey('notification-${item.id}'),
          item: item,
          now: now,
          onTap: () => _open(item),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.load(_filter, silent: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            ...rows,
            if (feed.loadingMore)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SegmentLabel extends StatelessWidget {
  final String label;

  const _SegmentLabel(this.label);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => ListView(
    physics: const NeverScrollableScrollPhysics(),
    children: [for (var i = 0; i < 6; i++) const SkeletonBlock(height: 88)],
  );
}

class _Centered extends StatelessWidget {
  final Widget child;

  const _Centered({required this.child});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: child),
  );
}

class _Empty extends StatelessWidget {
  final bool unreadOnly;

  /// A range of days is set: nothing matched it, which says nothing about the
  /// rest.
  final bool filtered;

  const _Empty({required this.unreadOnly, required this.filtered});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Scrollable, so a pull to refresh works on an empty list too.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  Icon(
                    unreadOnly
                        ? Icons.mark_email_read_outlined
                        : Icons.notifications_off_outlined,
                    size: 56,
                    color: theme.disabledColor,
                  ),
                  Text(
                    filtered
                        ? 'Nothing in these dates'
                        : unreadOnly
                        ? 'All caught up!'
                        : 'No notifications yet',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    filtered
                        ? 'Change or reset the dates in the filters to see more.'
                        : unreadOnly
                        ? 'You have read everything that was sent to you.'
                        : 'Approvals, requests and announcements will show up here.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
