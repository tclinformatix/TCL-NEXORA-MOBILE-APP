import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../providers/notificationProviders/notifications_provider.dart';
import '../../../routes/app_navigation.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/name_utils.dart';
import '../../../widgets/general/chips.dart';
import 'workspace_format.dart';
import 'workspace_widgets.dart';
import '../../../utils/decode_size.dart';
import '../../../theme/app_status_colors.dart';

const Color _headerEnd = Color(0xFF8B5CF6);

/// The bar and the hero share one left-to-right gradient, so they read as one
/// surface while both are showing. A little paler in light mode and deeper in
/// dark mode, in the same hues.
LinearGradient workspaceHeaderGradient(Brightness brightness) {
  final (toward, amount) = brightness == Brightness.dark
      ? (Colors.black, 0.3)
      : (Colors.white, 0.1);
  return LinearGradient(
    colors: [
      for (final color in const [AppTheme.primaryColorActive, _headerEnd])
        Color.lerp(color, toward, amount)!,
    ],
  );
}

/// Who the header greets, from whatever has answered so far.
class WorkspaceHeaderPerson {
  final String name;
  final String? photoUrl;
  final String? employeeId;
  final String? designation;
  final String? department;

  /// Today's attendance, once known.
  final StatusStyle? today;

  const WorkspaceHeaderPerson({
    required this.name,
    this.photoUrl,
    this.employeeId,
    this.designation,
    this.department,
    this.today,
  });
}

class WorkspaceAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double radius;

  const WorkspaceAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    Widget initials() => Center(
      child: Text(
        getInitials(name).isEmpty ? 'U' : getInitials(name),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: radius * 0.7,
          color: AppTheme.primaryColor,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return CircleAvatar(
      radius: radius,
      backgroundColor: Colors.white,
      child: ClipOval(
        child: SizedBox.square(
          dimension: radius * 2 - 3,
          child: url == null || url.isEmpty
              ? initials()
              : CachedNetworkImage(
                  imageUrl: url,
                  memCacheWidth: DecodeSize.coverWidth(context, radius * 2),
                  fit: BoxFit.cover,
                  placeholder: (_, _) => initials(),
                  errorWidget: (_, _, _) => initials(),
                ),
        ),
      ),
    );
  }
}

/// The bar that never leaves: the drawer, what page this is (who you are, once
/// the hero has scrolled away), the notifications and the approvals waiting.
class WorkspaceTopBar extends StatelessWidget {
  final ValueNotifier<bool> collapsed;
  final WorkspaceHeaderPerson person;
  final int approvals;
  final VoidCallback onOpenApprovals;

  const WorkspaceTopBar({
    super.key,
    required this.collapsed,
    required this.person,
    required this.approvals,
    required this.onOpenApprovals,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = theme.textTheme.bodyMedium?.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w700,
    );
    // Zero unless the page reaches behind the status bar.
    final inset = MediaQuery.paddingOf(context).top;
    final unread = context.watch<NotificationsProvider?>()?.unreadCount ?? 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White status bar icons on the gradient, in either theme.
      value: AppTheme.statusBarStyle(Brightness.dark),
      child: Container(
        constraints: BoxConstraints(minHeight: kToolbarHeight + inset),
        padding: EdgeInsets.fromLTRB(4, inset, 4, 0),
        decoration: BoxDecoration(
          gradient: workspaceHeaderGradient(Theme.of(context).brightness),
        ),
        child: Row(
          spacing: 4,
          children: [
            // A wide window has the menu beside the page, and no drawer. Then
            // the title lines up with the hero's avatar, 16 in.
            if (Scaffold.maybeOf(context)?.hasDrawer ?? true)
              IconButton(
                tooltip: 'Open navigation menu',
                color: Colors.white,
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_rounded),
              )
            else
              const SizedBox(width: 8),
            Expanded(
              child: ValueListenableBuilder<bool>(
                valueListenable: collapsed,
                builder: (context, isCollapsed, _) => AnimatedSwitcher(
                  duration: kWorkspaceMotion,
                  switchInCurve: kWorkspaceCurve,
                  switchOutCurve: kWorkspaceCurve,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, ?current],
                  ),
                  child: isCollapsed
                      ? Row(
                          key: const ValueKey('person'),
                          spacing: 8,
                          children: [
                            WorkspaceAvatar(
                              name: person.name,
                              photoUrl: person.photoUrl,
                              radius: 16,
                            ),
                            Expanded(
                              child: Text(
                                person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: title,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          'Employee Workspace',
                          key: const ValueKey('title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: title,
                        ),
                ),
              ),
            ),
            IconButton(
              tooltip: unread > 0
                  ? 'Notifications, $unread unread'
                  : 'Notifications',
              color: Colors.white,
              onPressed: () => AppNavigation.switchTo(AppRoutes.notifications),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                backgroundColor: context.statusColors.solid(StatusTone.warning),
                textColor: Colors.white,
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            IconButton(
              tooltip: 'Approvals waiting on you',
              color: Colors.white,
              onPressed: onOpenApprovals,
              icon: Badge(
                isLabelVisible: approvals > 0,
                label: Text(approvals > 99 ? '99+' : '$approvals'),
                backgroundColor: context.statusColors.solid(StatusTone.warning),
                textColor: Colors.white,
                child: const Icon(Icons.fact_check_outlined),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The greeting, which scrolls away under the bar. Tapping it opens the rest of
/// the identity facts.
class WorkspaceHero extends StatelessWidget {
  final WorkspaceHeaderPerson person;
  final DateTime now;
  final VoidCallback? onTap;

  const WorkspaceHero({
    super.key,
    required this.person,
    required this.now,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final soft = theme.textTheme.labelLarge?.copyWith(
      color: Colors.white.withAlpha(220),
    );
    final placement = [
      person.designation,
      person.department,
    ].whereType<String>().where((p) => p.isNotEmpty).join(' · ');
    final today = person.today;
    final employeeId = person.employeeId;

    return Container(
      decoration: BoxDecoration(
        gradient: workspaceHeaderGradient(Theme.of(context).brightness),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(
              spacing: 14,
              children: [
                WorkspaceAvatar(
                  name: person.name,
                  photoUrl: person.photoUrl,
                  radius: 34,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text('${greetingFor(now)},', style: soft),
                      Text(
                        person.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (placement.isNotEmpty)
                        Text(
                          placement,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: soft,
                        ),
                      if (employeeId != null || today != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (employeeId != null && employeeId.isNotEmpty)
                                SolidColorChip(
                                  label: employeeId,
                                  color: Colors.white.withAlpha(50),
                                  labelStyle: theme.textTheme.labelLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              if (today != null)
                                SolidColorChip(
                                  label: today.label,
                                  color: Colors.white,
                                  labelStyle: theme.textTheme.labelLarge
                                      ?.copyWith(
                                        color: AppTheme.primaryColorActive,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white.withAlpha(200),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
