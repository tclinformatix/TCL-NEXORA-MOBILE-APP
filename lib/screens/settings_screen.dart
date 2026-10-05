import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:provider/provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';

import '../../routes/app_routes.dart';
import 'app_shell.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget _buildSegment(
    BuildContext context, {
    required IconData icon,
    required String label,
    Color? iconColor,
  }) {
    final color = Theme.of(context).brightness == Brightness.dark ? Colors.white : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: iconColor ?? color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeSection(BuildContext context, ThemeProvider themeProvider) {
    return InfoCardDetailed(
      color: AppTheme.primaryColor,
      icon: Icons.palette_outlined,
      title: 'Theme',
      subtitle: 'Choose how Nexora looks on this device',
      rows: [
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<ThemeMode>(
            groupValue: themeProvider.themeMode,
            // thumbColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade700 : Colors.white,
            children: {
              ThemeMode.light: _buildSegment(
                context,
                icon: Icons.light_mode_rounded,
                iconColor: Colors.amber,
                label: 'Light',
              ),
              ThemeMode.dark: _buildSegment(
                context,
                icon: Icons.dark_mode,
                iconColor: Theme.of(context).brightness == Brightness.dark ? Colors.white : AppTheme.primaryColor,
                label: 'Dark',
              ),
              ThemeMode.system: _buildSegment(
                context,
                icon: Icons.brightness_auto_outlined,
                iconColor: Colors.blue,
                label: 'System',
              ),
            },
            onValueChanged: (mode) {
              if (mode != null) {
                themeProvider.setThemeMode(mode);
              }
            },
          ),
        ),
      ],
    );
  }

  String _formatFontScale(double factor) => '${(factor * 100).round()}%';

  Widget _fontSizeSection(BuildContext context, ThemeProvider themeProvider) {
    final isCustom = themeProvider.fontSizeMode == FontSizeMode.custom;

    return InfoCardDetailed(

      color: AppTheme.primaryColor,
      icon: Icons.format_size_rounded,
      title: 'Font Size',
      subtitle: 'Use the system text size, or set your own scale',
      rows: [
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<FontSizeMode>(
            groupValue: themeProvider.fontSizeMode,
            children: {
              FontSizeMode.system: _buildSegment(
                context,
                icon: Icons.phone_iphone_rounded,
                label: 'System Default',
              ),
              FontSizeMode.custom: _buildSegment(
                context,
                icon: Icons.tune_rounded,
                label: 'Custom',
              ),
            },
            onValueChanged: (mode) {
              if (mode != null) {
                themeProvider.setFontSizeMode(mode);
              }
            },
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !isCustom
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Scale', style: Theme.of(context).textTheme.bodySmall),
                          const Spacer(),
                          Text(
                            _formatFontScale(themeProvider.fontScaleFactor),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: AppTheme.primaryColor,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                      Slider(
                        value: themeProvider.fontScaleFactor,
                        min: kMinFontScaleFactor,
                        max: kMaxFontScaleFactor,
                        divisions: 30,
                        label: _formatFontScale(themeProvider.fontScaleFactor),
                        onChanged: themeProvider.setFontScaleFactor,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(100),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'The quick brown fox jumps over the lazy dog.',
                          textScaler: TextScaler.linear(themeProvider.fontScaleFactor),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return AppShell(
      currentRoute: AppRoutes.settings,
      child: CustomScrollView(
        slivers: [
          const CustomSliverAppBar(title: 'Settings'),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverToBoxAdapter(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 600;
                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _themeSection(context, themeProvider)),
                        const SizedBox(width: 12),
                        Expanded(child: _fontSizeSection(context, themeProvider)),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _themeSection(context, themeProvider),
                      const SizedBox(height: 12),
                      _fontSizeSection(context, themeProvider),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
