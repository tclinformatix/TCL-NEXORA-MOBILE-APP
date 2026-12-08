import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';

/// The widths every golden is drawn at.
const phone = Size(390, 844);
const tablet = Size(820, 1180);

/// [child] at phone and tablet sizes, in the light and the dark theme.
GoldenTestGroup screenGroup(
  Widget Function() child, {
  List<Size> sizes = const [phone, tablet],
}) => GoldenTestGroup(
  columns: sizes.length,
  children: [
    for (final dark in [false, true])
      for (final size in sizes)
        GoldenTestScenario(
          name:
              '${dark ? 'dark' : 'light'} ${size == phone ? 'phone' : 'tablet'}',
          child: SizedBox.fromSize(
            size: size,
            child: Theme(
              data: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              child: Builder(
                builder: (context) => Material(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: child(),
                ),
              ),
            ),
          ),
        ),
  ],
);
