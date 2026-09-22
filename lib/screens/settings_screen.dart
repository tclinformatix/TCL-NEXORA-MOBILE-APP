import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';

import '../../routes/app_routes.dart';
import 'app_shell.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget _sectionCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Card(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 18, color: AppTheme.primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      Text(subtitle, style: Theme.of(context).textTheme.labelLarge),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _themeSection(BuildContext context, ThemeProvider themeProvider) {
    return _sectionCard(
      context: context,
      icon: Icons.palette_outlined,
      title: 'Theme',
      subtitle: 'Choose how Nexora looks on this device',
      children: [
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(
              value: ThemeMode.light,
              label: Text('Light'),
              icon: Icon(Icons.light_mode_outlined, size: 18),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              label: Text('Dark'),
              icon: Icon(Icons.dark_mode_outlined, size: 18),
            ),
            ButtonSegment(
              value: ThemeMode.system,
              label: Text('System'),
              icon: Icon(Icons.brightness_auto_outlined, size: 18),
            ),
          ],
          selected: {themeProvider.themeMode},
          showSelectedIcon: false,
          onSelectionChanged: (selection) =>
              themeProvider.setThemeMode(selection.first),
        ),
      ],
    );
  }

  String _formatFontScale(double factor) => '${(factor * 100).round()}%';

  Widget _fontSizeSection(BuildContext context, ThemeProvider themeProvider) {
    final isCustom = themeProvider.fontSizeMode == FontSizeMode.custom;

    return _sectionCard(
      context: context,
      icon: Icons.format_size_rounded,
      title: 'Font Size',
      subtitle: 'Use the system text size, or set your own scale',
      children: [
        SegmentedButton<FontSizeMode>(
          segments: const [
            ButtonSegment(
              value: FontSizeMode.system,
              label: Text('System Default'),
              icon: Icon(Icons.phone_iphone_rounded, size: 18),
            ),
            ButtonSegment(
              value: FontSizeMode.custom,
              label: Text('Custom'),
              icon: Icon(Icons.tune_rounded, size: 18),
            ),
          ],
          selected: {themeProvider.fontSizeMode},
          showSelectedIcon: false,
          onSelectionChanged: (selection) =>
              themeProvider.setFontSizeMode(selection.first),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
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
                          style: Theme.of(context).textTheme.bodyMedium,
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
            sliver: SliverList.list(
              children: [
                _themeSection(context, themeProvider),
                const SizedBox(height: 16),
                _fontSizeSection(context, themeProvider),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
