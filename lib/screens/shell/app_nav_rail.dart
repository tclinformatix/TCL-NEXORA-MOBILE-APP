import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/common_properties_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/decode_size.dart';
import '../../utils/name_utils.dart';
import 'nav_destinations.dart';

/// The narrow menu beside the page on a tablet (and on a desktop with the
/// sidebar collapsed): one button per group, each opening a flyout of its
/// screens. It scrolls, since a full menu is taller than a landscape tablet.
class AppNavRail extends StatelessWidget {
  static const double width = 80;

  final String currentRoute;
  final List<NavPrimary> groups;
  final ValueChanged<NavChild> onNavigate;

  /// Shows the whole menu: the overlay drawer, or the sidebar on a desktop.
  final VoidCallback onExpand;
  final String expandTooltip;

  const AppNavRail({
    super.key,
    required this.currentRoute,
    required this.groups,
    required this.onNavigate,
    required this.onExpand,
    required this.expandTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.drawerTheme.backgroundColor ?? theme.colorScheme.surface,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              const SizedBox(height: 8),
              IconButton(
                tooltip: expandTooltip,
                onPressed: onExpand,
                icon: const Icon(Icons.menu_rounded),
              ),
              const SizedBox(height: 4),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (final group in groups)
                      _RailGroup(
                        group: group,
                        currentRoute: currentRoute,
                        onNavigate: onNavigate,
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: _RailAccount(onTap: onExpand),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailGroup extends StatelessWidget {
  final NavPrimary group;
  final String currentRoute;
  final ValueChanged<NavChild> onNavigate;

  const _RailGroup({
    required this.group,
    required this.currentRoute,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = group.contains(currentRoute);
    return MenuAnchor(
      style: const MenuStyle(alignment: AlignmentDirectional.topEnd),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            group.label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        for (final child in group.children)
          MenuItemButton(
            onPressed: () => onNavigate(child),
            child: Text(
              child.label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: child.route == currentRoute
                    ? AppTheme.primaryColor
                    : null,
                fontWeight: child.route == currentRoute
                    ? FontWeight.w700
                    : null,
              ),
            ),
          ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: group.label,
        waitDuration: const Duration(milliseconds: 500),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () =>
              controller.isOpen ? controller.close() : controller.open(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 52,
                  height: 30,
                  decoration: BoxDecoration(
                    color: selected ? _selectedRailColor : null,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    group.icon,
                    size: 20,
                    color: selected ? AppTheme.primaryColor : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  group.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _selectedRailColor = AppTheme.primaryColor.withAlpha(30);

class _RailAccount extends StatelessWidget {
  final VoidCallback onTap;

  const _RailAccount({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<CommonPropertiesProvider?>()?.user;
    final name = user?.fullName ?? '';
    final initials = getInitials(name);
    final photo = user?.profilePhotoUrl;
    Widget initialsText() => Center(
      child: Text(
        initials.isEmpty ? 'U' : initials,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppTheme.primaryColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return IconButton(
      tooltip: name.isEmpty ? 'Account' : '$name: account and settings',
      onPressed: onTap,
      icon: CircleAvatar(
        radius: 18,
        backgroundColor: AppTheme.primaryColor.withAlpha(30),
        child: ClipOval(
          child: SizedBox.expand(
            child: photo == null
                ? initialsText()
                : CachedNetworkImage(
                    imageUrl: photo,
                    memCacheWidth: DecodeSize.coverWidth(context, 36),
                    fit: BoxFit.cover,
                    placeholder: (_, _) => initialsText(),
                    errorWidget: (_, _, _) => initialsText(),
                  ),
          ),
        ),
      ),
    );
  }
}
