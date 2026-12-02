import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/notifications/notification_models.dart';
import '../../theme/app_theme.dart';
import '../dashboards/utils/workspace_widgets.dart';

/// How a notification looks: the web's own mapping of type to icon and colour,
/// with the same nudge from the wording of the title (an "approved" is good news
/// whatever type the sender gave it).
({IconData icon, Color color}) notificationStyle(AppNotification item) {
  final title = item.title.toLowerCase();
  var kind = item.kind;
  if (title.contains('approved') || title.contains('success')) {
    kind = NotificationKind.success;
  } else if (title.contains('rejected') ||
      title.contains('denied') ||
      title.contains('failed')) {
    kind = NotificationKind.error;
  } else if (title.contains('warning') || title.contains('pending')) {
    kind = NotificationKind.warning;
  }
  return switch (kind) {
    NotificationKind.info => (
      icon: Icons.info_outline_rounded,
      color: Colors.blue,
    ),
    NotificationKind.success => (
      icon: Icons.check_circle_outline_rounded,
      color: Colors.green,
    ),
    NotificationKind.warning => (
      icon: Icons.warning_amber_rounded,
      color: Colors.amber.shade800,
    ),
    NotificationKind.error => (
      icon: Icons.highlight_off_rounded,
      color: AppTheme.dangerColor,
    ),
    NotificationKind.announcement => (
      icon: Icons.campaign_outlined,
      color: Colors.deepPurple,
    ),
    NotificationKind.reminder => (
      icon: Icons.schedule_rounded,
      color: Colors.blueGrey,
    ),
    NotificationKind.alert => (
      icon: Icons.notification_important_outlined,
      color: Colors.red.shade700,
    ),
    NotificationKind.system => (
      icon: Icons.settings_outlined,
      color: Colors.blueGrey,
    ),
  };
}

/// The day heading a notification is listed under.
String notificationDayLabel(DateTime? at, DateTime now) {
  if (at == null) return 'Earlier';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return 'This week';
  return 'Earlier';
}

/// When it came: the time of day for today's, the date for older ones, and the
/// server's own wording where the time could not be read.
String notificationWhen(AppNotification item, DateTime now) {
  final at = item.createdAt;
  if (at == null) {
    return item.timeAgo.isEmpty ? '' : '${item.timeAgo.split(',').first} ago';
  }
  final sameDay =
      at.year == now.year && at.month == now.month && at.day == now.day;
  if (sameDay) return DateFormat.jm().format(at);
  return at.year == now.year
      ? DateFormat('d MMM, h:mm a').format(at)
      : DateFormat('d MMM y').format(at);
}

class NotificationDayHeader extends StatelessWidget {
  final String label;

  const NotificationDayHeader(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(letterSpacing: 1.4),
      ),
    );
  }
}

/// One notification in the list. Unread ones are set apart by an accent edge,
/// a bolder title and a dot; the ones that lead somewhere show an arrow.
class NotificationTile extends StatelessWidget {
  final AppNotification item;
  final DateTime now;
  final VoidCallback onTap;

  const NotificationTile({
    super.key,
    required this.item,
    required this.now,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = notificationStyle(item);
    final unread = !item.read;
    final meta = [
      notificationWhen(item, now),
      if (item.companyName != null) item.companyName!,
    ].where((part) => part.isNotEmpty).join(' · ');

    return Semantics(
      button: true,
      label: '${unread ? 'Unread. ' : ''}${item.title}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Material(
          color: unread
              ? style.color.withAlpha(20)
              : theme.cardTheme.color ?? theme.colorScheme.surface,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: unread ? style.color.withAlpha(70) : Colors.transparent,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconBadge(icon: style.icon, color: style.color, size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: unread
                                      ? theme.textTheme.bodyMedium?.color
                                      : null,
                                  fontWeight: unread
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            if (unread)
                              Padding(
                                padding: const EdgeInsets.only(left: 8, top: 5),
                                child: Container(
                                  key: const ValueKey('unread-dot'),
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: style.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (item.description.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            item.description,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                meta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                            if (item.hasLink)
                              Icon(
                                Icons.arrow_outward_rounded,
                                size: 16,
                                color: theme.textTheme.labelMedium?.color,
                              ),
                          ],
                        ),
                      ],
                    ),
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
