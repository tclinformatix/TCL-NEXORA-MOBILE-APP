import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nexora/utils/color_utils.dart';

import 'app_status_colors.dart';

/// Contains the set of properties that define the app theme.
class AppTheme {
  // Private constructor to prevent instantiation
  AppTheme._();

  /// Status bar icons that read against a [surface] of that brightness. The
  /// last style applied sticks, so the root of the app states the theme's own
  /// and only what differs from it overrides.
  static SystemUiOverlayStyle statusBarStyle(Brightness surface) {
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      // Android names the icons' brightness, iOS the bar's.
      statusBarIconBrightness: surface == Brightness.dark
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: surface,
    );
  }

  // Background and Foreground colors
  static const Color primaryBackgroundColor = Color(0xFFF0F0F2);
  // static const Color secondaryBackgroundColor = Color(0xFFE6E6E6);
  static const Color secondaryBackgroundColor = Color(0xFFFFFFFF);
  static const Color primaryBackgroundColorDark = Color(0xFF141A21);
  static const Color secondaryBackgroundColorDark = Color(0xFF202831);
  static const Color tertiaryBackgroundColor = Color(0xFFFAFAFA);
  static const Color tertiaryBackgroundColorDark = Color(0xFF1C252E);

  static const Color primaryForegroundColor = Color(0xFF42474D);
  static const Color primaryForegroundColorDark = Color(0xFFBACAD9);
  static const Color secondaryForegroundColor = Color(0xFF595959);
  static const Color secondaryForegroundColorDark = Color(0xFF9BABBF);
  static const Color tertiaryForegroundColor = Color(0xFF525A66);
  static const Color tertiaryForegroundColorDark = Color(0xFF8391A2);

  // Key elements colors
  static const Color primaryColor = Color(0xFF604ae3);
  static const Color primaryColorActive = Color(0xFF4d3bb6);
  static const Color primaryBorderColorActive = Color(0xFF4d3bb6);

  // static const Color secondaryColor = Color(0xFF9035E3);
  // static const Color secondaryColorActive = Color(0xFF8230CC);
  // static const Color secondaryBorderColorActive = Color(0xFF8230CC);

  static const Color secondaryColor = Colors.blue;
  static const Color secondaryColorActive = Colors.blueAccent;
  static const Color secondaryBorderColorActive = Colors.blueAccent;

  static const Color disabledBackgroundColor = Color(0xFFB3B3B3);
  static const Color disabledForegroundColor = Color(0xFF535B66);

  static const Color dangerColor = Color(0xFFe96767);
  static const Color dangerColorActive = Color(0xFFba5252);

  static const Color formFieldColor = Color(0x4DA3B6CC);
  static const Color formFieldColorDisabled = Color(0x4D7A8999);
  static const Color formFieldColorDark = Color(0xFF262F39);
  static const Color formFieldColorDarkDisabled = Color(0xFF333F4D);
  static const Color formFieldBorderColor = Color(0xCCA3B6CC);
  static const Color formFieldBorderColorDark = Color(0xFF475766);
  static const Color formFieldBorderColorActive = Color(0xFF2E8DE6);
  static const Color formFieldBorderColorActiveDark = Color(0xFF2E8DE6);
  static const Color formFieldBorderColorDisabled = Color(0xFFCFDAE6);
  static const Color formFieldBorderColorDisabledDark = Color(0x335C6166);
  static final Color formFieldBorderColorError = const Color(
    0xFFF2A4A4,
  ).withAlpha(127);
  static const Color formFieldBorderColorErrorActive = Color(
    0xFFF2A4A4,
  );

  // Appbar properties
  static const double appbarElevation = 8;
  static const double appbarHeight = 60;
  static const double appbarIconSize = 24;
  static const double appbarTitleSize = 18;
  static const EdgeInsetsGeometry appbarActionsPadding = EdgeInsets.symmetric(
    horizontal: 15,
  );
  static const AppBarTheme defaultAppBarTheme = AppBarTheme(
    elevation: appbarElevation,
    backgroundColor: primaryBackgroundColor,
    foregroundColor: primaryForegroundColor,
    surfaceTintColor: Colors.transparent,
    toolbarHeight: appbarHeight,
    iconTheme: IconThemeData(
      color: primaryForegroundColor,
      size: appbarIconSize,
    ),
    actionsIconTheme: IconThemeData(
      color: primaryForegroundColor,
      size: appbarIconSize,
    ),
    actionsPadding: appbarActionsPadding,
  );

  // Text Properties
  static final TextStyle defaultTextStyle = GoogleFonts.figtree(
    fontSize: 12,
    fontWeight: FontWeight.normal,
    color: primaryForegroundColor,
  );
  static final TextTheme defaultTextTheme = TextTheme(
    displayLarge: defaultTextStyle.copyWith(
      fontSize: 40,
      color: primaryForegroundColor,
    ),
    displayMedium: defaultTextStyle.copyWith(
      fontSize: 35,
      color: primaryForegroundColor,
    ),
    displaySmall: defaultTextStyle.copyWith(
      fontSize: 30,
      color: secondaryForegroundColor,
    ),
    headlineLarge: defaultTextStyle.copyWith(
      fontSize: 25,
      color: primaryForegroundColor,
    ),
    headlineMedium: defaultTextStyle.copyWith(
      fontSize: 20,
      color: primaryForegroundColor,
    ),
    headlineSmall: defaultTextStyle.copyWith(
      fontSize: 15,
      color: secondaryForegroundColor,
    ),
    titleLarge: defaultTextStyle.copyWith(
      fontSize: 25,
      color: primaryForegroundColor,
    ),
    titleMedium: defaultTextStyle.copyWith(
      fontSize: 22,
      color: primaryForegroundColor,
    ),
    titleSmall: defaultTextStyle.copyWith(
      fontSize: 18,
      color: secondaryForegroundColor,
    ),
    bodyLarge: defaultTextStyle.copyWith(
      fontSize: 18,
      color: primaryForegroundColor,
    ),
    bodyMedium: defaultTextStyle.copyWith(
      fontSize: 16,
      color: primaryForegroundColor,
    ),
    bodySmall: defaultTextStyle.copyWith(
      fontSize: 14,
      color: secondaryForegroundColor,
    ),
    labelLarge: defaultTextStyle.copyWith(
      fontSize: 12,
      color: secondaryForegroundColor,
    ),
    labelMedium: defaultTextStyle.copyWith(
      fontSize: 12,
      color: primaryForegroundColor,
    ),
    labelSmall: defaultTextStyle.copyWith(
      fontSize: 11,
      color: secondaryForegroundColor,
    ),
  );

  static IconThemeData defaultIconTheme = IconThemeData(
    color: primaryForegroundColor.toMaterialColor.shade700,
  );

  // static final TextTheme defaultTextThemeDark = TextTheme(
  //   displayLarge: defaultTextStyle.copyWith(
  //     fontSize: 40,
  //     color: primaryForegroundColorDark,
  //   ),
  //   displayMedium: defaultTextStyle.copyWith(
  //     fontSize: 35,
  //     color: primaryForegroundColorDark,
  //   ),
  //   displaySmall: defaultTextStyle.copyWith(
  //     fontSize: 30,
  //     color: secondaryForegroundColorDark,
  //   ),
  //   headlineLarge: defaultTextStyle.copyWith(
  //     fontSize: 25,
  //     color: primaryForegroundColorDark,
  //   ),
  //   headlineMedium: defaultTextStyle.copyWith(
  //     fontSize: 20,
  //     color: primaryForegroundColorDark,
  //   ),
  //   headlineSmall: defaultTextStyle.copyWith(
  //     fontSize: 15,
  //     color: secondaryForegroundColorDark,
  //   ),
  //   titleLarge: defaultTextStyle.copyWith(
  //     fontSize: 30,
  //     color: primaryForegroundColorDark,
  //   ),
  //   titleMedium: defaultTextStyle.copyWith(
  //     fontSize: 25,
  //     color: primaryForegroundColorDark,
  //   ),
  //   titleSmall: defaultTextStyle.copyWith(
  //     fontSize: 20,
  //     color: secondaryForegroundColorDark,
  //   ),
  //   bodyLarge: defaultTextStyle.copyWith(
  //     fontSize: 18,
  //     color: primaryForegroundColorDark,
  //   ),
  //   bodyMedium: defaultTextStyle.copyWith(
  //     fontSize: 16,
  //     color: primaryForegroundColorDark,
  //   ),
  //   bodySmall: defaultTextStyle.copyWith(
  //     fontSize: 14,
  //     color: primaryForegroundColorDark,
  //   ),
  //   labelLarge: defaultTextStyle.copyWith(
  //     fontSize: 12,
  //     color: primaryForegroundColorDark,
  //   ),
  //   labelMedium: defaultTextStyle.copyWith(
  //     fontSize: 10,
  //     color: primaryForegroundColorDark,
  //   ),
  //   labelSmall: defaultTextStyle.copyWith(
  //     fontSize: 8,
  //     color: secondaryForegroundColorDark,
  //   ),
  // );

  static final TextTheme defaultTextThemeDark = defaultTextTheme.copyWith(
    displayLarge: defaultTextTheme.displayLarge?.copyWith(
      color: primaryForegroundColorDark,
    ),
    displayMedium: defaultTextTheme.displayMedium?.copyWith(
      color: primaryForegroundColorDark,
    ),
    displaySmall: defaultTextTheme.displaySmall?.copyWith(
      color: secondaryForegroundColorDark,
    ),
    headlineLarge: defaultTextTheme.headlineLarge?.copyWith(
      color: primaryForegroundColorDark,
    ),
    headlineMedium: defaultTextTheme.headlineMedium?.copyWith(
      color: primaryForegroundColorDark,
    ),
    headlineSmall: defaultTextTheme.headlineSmall?.copyWith(
      color: secondaryForegroundColorDark,
    ),
    titleLarge: defaultTextTheme.titleLarge?.copyWith(
      color: primaryForegroundColorDark,
    ),
    titleMedium: defaultTextTheme.titleMedium?.copyWith(
      color: primaryForegroundColorDark,
    ),
    titleSmall: defaultTextTheme.titleSmall?.copyWith(
      color: secondaryForegroundColorDark,
    ),
    bodyLarge: defaultTextTheme.bodyLarge?.copyWith(
      color: primaryForegroundColorDark,
    ),
    bodyMedium: defaultTextTheme.bodyMedium?.copyWith(
      color: primaryForegroundColorDark,
    ),
    bodySmall: defaultTextTheme.bodySmall?.copyWith(
      color: secondaryForegroundColorDark,
    ),
    labelLarge: defaultTextTheme.labelLarge?.copyWith(
      color: secondaryForegroundColorDark,
    ),
    labelMedium: defaultTextTheme.labelMedium?.copyWith(
      color: primaryForegroundColorDark,
    ),
    labelSmall: defaultTextTheme.labelSmall?.copyWith(
      color: secondaryForegroundColorDark,
    ),
  );

  // Actionable elements styles
  static final ButtonStyle defaultPrimaryButtonStyle = ButtonStyle(
    elevation: WidgetStateProperty.all<double>(5),
    backgroundColor: WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return disabledBackgroundColor;
      }
      return primaryColor;
    }),
    foregroundColor: WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return disabledForegroundColor;
      }
      return Colors.white;
    }),
    overlayColor: WidgetStateProperty.all<Color>(primaryColorActive),
    shape: WidgetStateProperty.all<RoundedSuperellipseBorder>(
      const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
    ),
    textStyle: WidgetStateProperty.all<TextStyle>(defaultTextTheme.bodyMedium!)
  );

  static final ButtonStyle defaultOutlinedButtonStyle = ButtonStyle(
    elevation: WidgetStateProperty.all<double>(0),
    foregroundColor: WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.blueGrey.withAlpha(120);
      }
      if (
      states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.focused)
      ) {
        return Colors.white;
      }
      return secondaryColor;
    }),
    backgroundColor: WidgetStateColor.resolveWith((states) {
      if (
      states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.focused)
      ) {
        return secondaryColor;
      }
      return Colors.transparent;
    }),
    side: WidgetStateBorderSide.resolveWith((states) {
      return BorderSide(
        color: states.contains(WidgetState.disabled) ?
        Colors.blueGrey.withAlpha(120) :
        secondaryColor,
      );
    }),
    textStyle: WidgetStateProperty.all<TextStyle>(defaultTextTheme.bodyMedium!)
  );

  static const IconButtonThemeData defaultIconButtonTheme = IconButtonThemeData(
    // style: ButtonStyle(
    //   backgroundColor: WidgetStatePropertyAll(Colors.transparent),
    // ),
  );

  static final TextButtonThemeData defaultTextButtonTheme = TextButtonThemeData(
    style: TextButton.styleFrom(
      // Density also shrinks the tap target (48 - 8 when compact), so it
      // follows the platform: standard on touch screens, where the target is
      // padded to 48 x 48, and compact on desktops.
      visualDensity: VisualDensity.adaptivePlatformDensity,
      minimumSize: const Size(48, 0),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    ),
  );

  static final FloatingActionButtonThemeData defaultFloatingActionButtonTheme = FloatingActionButtonThemeData(
    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
    backgroundColor: primaryColor,
    foregroundColor: Colors.white,
  );

  static final CheckboxThemeData defaultCheckboxTheme = CheckboxThemeData(
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(4),
    ),
    fillColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.selected)) {
        return primaryColor;
      }
      return Colors.transparent;
    }),
    checkColor: WidgetStateProperty.all<Color>(Colors.white),
    // side: const BorderSide(color: primaryColor),
    side: WidgetStateBorderSide.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return const BorderSide(color: Colors.grey);
      }
      if (states.contains(WidgetState.selected)) {
        return const BorderSide(color: primaryColorActive);
      }
      return const BorderSide(color: primaryColor);
    })
  );

  static final ListTileThemeData defaultListTileThemeData = ListTileThemeData(
    visualDensity: VisualDensity.compact,
    leadingAndTrailingTextStyle: defaultTextTheme.labelLarge,
    titleTextStyle: defaultTextTheme.bodyMedium?.apply(
      color: primaryForegroundColor
    ),
    subtitleTextStyle: defaultTextTheme.labelLarge?.apply(
      color: secondaryForegroundColor
    )
  );

  static final SwitchThemeData defaultSwitchTheme = SwitchThemeData(
    trackOutlineWidth: WidgetStateProperty.resolveWith<double?>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return 2;
      }
      return 1;
    }),

  );

  static final InputDecorationThemeData lightInputDecorationTheme = InputDecorationThemeData(
    hintStyle: AppTheme.defaultTextTheme.bodySmall?.copyWith(
      color: AppTheme.secondaryForegroundColor.withAlpha(120),
    ),
    filled: true,
    fillColor: WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return formFieldColorDisabled;
      }
      return formFieldColor;
    }),
    border: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: AppTheme.formFieldBorderColor),
    ),
    enabledBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: AppTheme.formFieldBorderColor),
    ),
    focusedBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: AppTheme.formFieldBorderColorActive),
    ),
    errorBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: AppTheme.dangerColor),
    ),
    focusedErrorBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: AppTheme.dangerColorActive),
    ),
    disabledBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: AppTheme.formFieldBorderColorDisabled),
    ),
    // suffixIconColor: AppTheme.secondaryForegroundColor,
  );

  static final InputDecorationThemeData darkInputDecorationTheme = InputDecorationThemeData(
    hintStyle: AppTheme.defaultTextTheme.bodySmall?.copyWith(
      color: AppTheme.secondaryForegroundColorDark.withAlpha(120),
    ),
    filled: true,
    fillColor: WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return formFieldColorDarkDisabled;
      }
      return formFieldColorDark;
    }),
    border: lightInputDecorationTheme.border?.copyWith(
      borderSide: const BorderSide(color: AppTheme.formFieldBorderColorDark),
    ),
    enabledBorder: lightInputDecorationTheme.enabledBorder?.copyWith(
      borderSide: const BorderSide(color: AppTheme.formFieldBorderColorDark),
    ),
    focusedBorder: lightInputDecorationTheme.focusedBorder?.copyWith(
      borderSide: const BorderSide(color: AppTheme.formFieldBorderColorActiveDark),
    ),
    errorBorder: lightInputDecorationTheme.errorBorder?.copyWith(
      borderSide: BorderSide(color: AppTheme.formFieldBorderColorError),
    ),
    focusedErrorBorder: lightInputDecorationTheme.focusedErrorBorder?.copyWith(
      borderSide: const BorderSide(color: AppTheme.formFieldBorderColorErrorActive),
    ),
    disabledBorder: lightInputDecorationTheme.disabledBorder?.copyWith(
      borderSide: const BorderSide(color: AppTheme.formFieldBorderColorDisabledDark),
    ),
    // suffixIconColor: AppTheme.secondaryForegroundColorDark,
  );

  static DrawerThemeData defaultDrawerTheme = DrawerThemeData(
    shape: Border(right: BorderSide(color: Colors.grey.withAlpha(60))),
    endShape: Border(left: BorderSide(color: Colors.grey.withAlpha(60))),
    backgroundColor: ThemeData.light().colorScheme.surface.withAlpha(100),
    scrimColor: Colors.white54
  );

  static final CardThemeData defaultCardTheme = CardThemeData(
    shadowColor: Colors.black.withAlpha(100),
    color: secondaryBackgroundColor,
    elevation: 5,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(10),
    ),
  );

  static DialogThemeData defaultDialogTheme = DialogThemeData(
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(16),
    ),
    insetPadding: const EdgeInsets.all(16),
    backgroundColor: tertiaryBackgroundColor,
  );

  static BottomSheetThemeData defaultBottomSheetTheme = const BottomSheetThemeData(
    dragHandleSize: Size(72, 6),
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(26),
        topRight: Radius.circular(26),
      )
    )
  );

  static ChipThemeData defaultChipTheme = ChipThemeData(
    padding: EdgeInsets.zero,
    labelPadding: const EdgeInsets.only(left:4, right: 8),
    disabledColor: Colors.grey.withAlpha(30),
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadiusGeometry.circular(24),
    ),
    checkmarkColor: primaryColor,
    backgroundColor: ThemeData.light().colorScheme.surfaceContainer,
    selectedColor: Colors.blue.shade800.withAlpha(60),
  );

  static BadgeThemeData defaultBadgeTheme = BadgeThemeData(
    textStyle: defaultTextTheme.labelMedium,
  );

  static DatePickerThemeData defaultDatePickerTheme = DatePickerThemeData(
    headerBackgroundColor: primaryColor,
    headerForegroundColor: Colors.white,
    confirmButtonStyle: defaultTextButtonTheme.style?.copyWith(
      visualDensity: VisualDensity.comfortable,
      padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 24, vertical: 16)),
    ),
    cancelButtonStyle: defaultTextButtonTheme.style?.copyWith(
      visualDensity: VisualDensity.comfortable,
      padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 24, vertical: 16)),
    )
  );

  static PopupMenuThemeData defaultPopupMenuTheme = PopupMenuThemeData(
    position: PopupMenuPosition.under,
    elevation: 8,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(16),
    ),
  );

  static TabBarThemeData defaultTabBarTheme = TabBarThemeData(
    labelStyle: defaultTextTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
    unselectedLabelStyle: defaultTextTheme.bodyMedium,
    labelColor: primaryColor,
    overlayColor: WidgetStateProperty.all(Colors.transparent),
  );

  /// The light theme properties for this app.
  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorSchemeSeed: primaryColor,
    extensions: const [AppStatusColors.light],

    appBarTheme: defaultAppBarTheme,
    textTheme: defaultTextTheme,
    primaryTextTheme: defaultTextTheme,
    iconTheme: defaultIconTheme,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: defaultPrimaryButtonStyle,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: defaultOutlinedButtonStyle,
    ),
    floatingActionButtonTheme: defaultFloatingActionButtonTheme,
    iconButtonTheme: defaultIconButtonTheme,
    textButtonTheme: defaultTextButtonTheme,

    scaffoldBackgroundColor: primaryBackgroundColor,

    drawerTheme: defaultDrawerTheme,

    checkboxTheme: defaultCheckboxTheme,
    switchTheme: defaultSwitchTheme,
    chipTheme: defaultChipTheme,
    badgeTheme: defaultBadgeTheme,

    // The dark theme's pale cursor was all but invisible on white fields.
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primaryColor,
      selectionColor: primaryColor.withAlpha(70),
      selectionHandleColor: primaryColor,
    ),
    inputDecorationTheme: lightInputDecorationTheme,
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: lightInputDecorationTheme,
      textStyle: defaultTextTheme.bodySmall,
    ),

    listTileTheme: defaultListTileThemeData,

    cardTheme: defaultCardTheme,
    dialogTheme: defaultDialogTheme,
    bottomSheetTheme: defaultBottomSheetTheme.copyWith(
      modalBackgroundColor: tertiaryBackgroundColor
    ),

    datePickerTheme: defaultDatePickerTheme,
    popupMenuTheme: defaultPopupMenuTheme,

    tabBarTheme: defaultTabBarTheme,
  );

  /// The dark theme properties for this app.
  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorSchemeSeed: primaryColor,
    extensions: const [AppStatusColors.dark],

    appBarTheme: defaultAppBarTheme.copyWith(
      backgroundColor: primaryBackgroundColorDark,
      foregroundColor: primaryForegroundColorDark,
      iconTheme: const IconThemeData(
        color: primaryForegroundColorDark,
        size: appbarIconSize,
      ),
      actionsIconTheme: const IconThemeData(
        color: primaryForegroundColorDark,
        size: appbarIconSize,
      ),
    ),

    textTheme: defaultTextThemeDark,
    primaryTextTheme: defaultTextThemeDark,
    iconTheme: defaultIconTheme.copyWith(
      color: primaryForegroundColorDark,
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: defaultPrimaryButtonStyle,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: defaultOutlinedButtonStyle,
    ),
    floatingActionButtonTheme: defaultFloatingActionButtonTheme,
    iconButtonTheme: defaultIconButtonTheme,
    textButtonTheme: defaultTextButtonTheme,

    scaffoldBackgroundColor: primaryBackgroundColorDark,

    drawerTheme: defaultDrawerTheme.copyWith(
      backgroundColor: ThemeData.dark().colorScheme.surface.withAlpha(100),
      scrimColor: Colors.black45
    ),

    checkboxTheme: defaultCheckboxTheme,
    switchTheme: defaultSwitchTheme,
    chipTheme: defaultChipTheme.copyWith(
      backgroundColor: ThemeData.dark().colorScheme.surfaceContainer,
      selectedColor: Colors.blue.shade300.withAlpha(60),
    ),
    badgeTheme: defaultBadgeTheme,

    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primaryForegroundColorDark,
      selectionColor: primaryForegroundColorDark.withAlpha(120),
      selectionHandleColor: primaryForegroundColorDark,
    ),
    inputDecorationTheme: darkInputDecorationTheme,

    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: darkInputDecorationTheme.copyWith(isDense: true),
      textStyle: defaultTextTheme.bodySmall?.copyWith(
        color: primaryForegroundColorDark,
      ),
    ),

    listTileTheme: defaultListTileThemeData.copyWith(
      titleTextStyle: defaultTextTheme.bodyMedium?.apply(
        color: primaryForegroundColorDark
      ),
      subtitleTextStyle: defaultTextTheme.labelLarge?.apply(
        color: secondaryForegroundColorDark
      )
    ),

    cardTheme: defaultCardTheme.copyWith(
      color: secondaryBackgroundColorDark,
    ),
    dialogTheme: defaultDialogTheme.copyWith(
      backgroundColor: tertiaryBackgroundColorDark,
    ),
    bottomSheetTheme: defaultBottomSheetTheme.copyWith(
        modalBackgroundColor: tertiaryBackgroundColorDark
    ),

    datePickerTheme: defaultDatePickerTheme,
    popupMenuTheme: defaultPopupMenuTheme,

    tabBarTheme: defaultTabBarTheme.copyWith(
      unselectedLabelColor: secondaryForegroundColorDark
    ),
  );
}
