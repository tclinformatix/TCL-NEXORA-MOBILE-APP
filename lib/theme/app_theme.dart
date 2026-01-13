import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Contains the set of properties that define the app theme.
class AppTheme {
  // Private constructor to prevent instantiation
  AppTheme._();

  // Background and Foreground colors
  static final Color primaryBackgroundColor = Color(0xFFFFFFFF);
  static final Color secondaryBackgroundColor = Color(0xFFF3F3F3);
  static final Color primaryBackgroundColorDark = Color(0xFF141A21);
  static final Color secondaryBackgroundColorDark = Color(0xFF202831);
  static final Color tertiaryBackgroundColor = Color(0xFF1C252E);
  static final Color tertiaryBackgroundColorDark = Color(0xFF1C252E);

  static final Color primaryForegroundColor = Color(0xFF42474D);
  static final Color primaryForegroundColorDark = Color(0xFFAAB8C5);
  static final Color secondaryForegroundColor = Color(0xFF666666);
  static final Color secondaryForegroundColorDark = Color(0xFF8391A2);
  static final Color tertiaryForegroundColor = Color(0xFF525A66);
  static final Color tertiaryForegroundColorDark = Color(0xFF8391A2);

  // Key elements colors
  static final Color primaryColor = Color(0xFF604ae3);
  static final Color primaryColorActive = Color(0xFF4d3bb6);
  static final Color primaryColorDisabled = Color(0xFFFFFFFF);
  static final Color primaryBorderColorActive = Color(0xFF4d3bb6);
  static final Color primaryBorderColorDisabled = Color(0xFFFFFFFF);
  static final Color dangerColor = Color(0xFFe96767);
  static final Color dangerColorActive = Color(0xFFba5252);

  static final Color formFieldColor = Color(0x80A3B6CC);
  static final Color formFieldColorDark = Color(0xFF262F39);
  static final Color formFieldBorderColor = Color(0xCCA3B6CC);
  static final Color formFieldBorderColorDark = Color(0xFF2F3943);
  static final Color formFieldBorderColorActive = Color(0xFF2E8DE6);
  static final Color formFieldBorderColorActiveDark = Color(0xFF596D80);
  static final Color formFieldBorderColorDisabled = Color(0xFF596D80);
  static final Color formFieldBorderColorError = Color(
    0xFFF2A4A4,
  ).withAlpha(127);
  static final Color formFieldBorderColorErrorActive = Color(
    0xFFF2A4A4,
  );

  // Appbar properties
  static final double appbarElevation = 8;
  static final double appbarHeight = 60;
  static final double appbarIconSize = 24;
  static final double appbarTitleSize = 18;
  static final EdgeInsetsGeometry appbarActionsPadding = EdgeInsets.symmetric(
    horizontal: 15,
  );
  static final AppBarTheme defaultAppBarTheme = AppBarTheme(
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
      fontSize: 30,
      color: primaryForegroundColor,
    ),
    titleMedium: defaultTextStyle.copyWith(
      fontSize: 25,
      color: primaryForegroundColor,
    ),
    titleSmall: defaultTextStyle.copyWith(
      fontSize: 20,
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
      fontSize: 10,
      color: primaryForegroundColor,
    ),
    labelSmall: defaultTextStyle.copyWith(
      fontSize: 8,
      color: secondaryForegroundColor,
    ),
  );

  // Actionable elements styles
  static final ButtonStyle defaultPrimaryButtonStyle = ButtonStyle(
    elevation: WidgetStateProperty.all<double>(0),
    backgroundColor: WidgetStateProperty.all<Color>(primaryColor),
    foregroundColor: WidgetStateProperty.all<Color>(Colors.white),
    overlayColor: WidgetStateProperty.all<Color>(primaryColorActive),
    shape: WidgetStateProperty.all<RoundedRectangleBorder>(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: primaryColor),
      ),
    ),
  );

  static final ButtonStyle defaultOutlinedButtonStyle = ButtonStyle(
    elevation: WidgetStateProperty.all<double>(0),
    backgroundColor: WidgetStateProperty.all<Color>(Colors.transparent),
    foregroundColor: WidgetStateProperty.all<Color>(primaryColor),
    shape: WidgetStateProperty.all<RoundedRectangleBorder>(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: primaryColor),
      ),
    ),
  );

  static final IconButtonThemeData defaultIconButtonTheme = IconButtonThemeData(
    // style: ButtonStyle(
    //   backgroundColor: WidgetStatePropertyAll(Colors.transparent),
    // ),
  );

  static final TextButtonThemeData defaultTextButtonTheme = TextButtonThemeData(
    style: TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      minimumSize: Size.zero,
      padding: EdgeInsets.symmetric(horizontal: 4),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );

  static final CheckboxThemeData defaultCheckboxTheme = CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      if (states.contains(WidgetState.selected)) {
        return primaryColor;
      }
      return Colors.transparent;
    }),
    checkColor: WidgetStateProperty.all<Color>(Colors.white),
    side: BorderSide(color: primaryColor),
  );

  /// The light theme properties for this app.
  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorSchemeSeed: Colors.white,

    appBarTheme: defaultAppBarTheme,
    textTheme: defaultTextTheme,

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: defaultPrimaryButtonStyle,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: defaultOutlinedButtonStyle,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
    ),
    iconButtonTheme: defaultIconButtonTheme,
    textButtonTheme: defaultTextButtonTheme,

    scaffoldBackgroundColor: primaryBackgroundColor,

    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primaryForegroundColorDark,
      selectionColor: primaryForegroundColorDark.withAlpha(120),
      selectionHandleColor: primaryForegroundColorDark,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      hintStyle: AppTheme.defaultTextTheme.bodySmall?.copyWith(
        color: AppTheme.secondaryForegroundColor.withAlpha(120),
      ),
      filled: true,
      fillColor: formFieldColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColorActive),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.dangerColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.dangerColorActive),
      ),
      // suffixIconColor: AppTheme.secondaryForegroundColor,
    ),


    checkboxTheme: defaultCheckboxTheme,
  );

  /// The dark theme properties for this app.
  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorSchemeSeed: secondaryBackgroundColor,

    appBarTheme: defaultAppBarTheme.copyWith(
      backgroundColor: primaryBackgroundColorDark,
      foregroundColor: primaryForegroundColorDark,
      iconTheme: IconThemeData(
        color: primaryForegroundColorDark,
        size: appbarIconSize,
      ),
      actionsIconTheme: IconThemeData(
        color: primaryForegroundColorDark,
        size: appbarIconSize,
      ),
    ),

    textTheme: defaultTextTheme.copyWith(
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
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: defaultPrimaryButtonStyle,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: defaultOutlinedButtonStyle,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
    ),
    iconButtonTheme: defaultIconButtonTheme,
    textButtonTheme: defaultTextButtonTheme,

    scaffoldBackgroundColor: primaryBackgroundColorDark,

    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primaryForegroundColorDark,
      selectionColor: primaryForegroundColorDark.withAlpha(120),
      selectionHandleColor: primaryForegroundColorDark,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      hintStyle: AppTheme.defaultTextTheme.bodySmall?.copyWith(
        color: AppTheme.secondaryForegroundColorDark.withAlpha(120),
      ),
      filled: true,
      fillColor: formFieldColorDark,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColorDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColorDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColorActiveDark),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColorError),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.formFieldBorderColorErrorActive),
      ),
      // suffixIconColor: AppTheme.secondaryForegroundColorDark,
    ),

    checkboxTheme: defaultCheckboxTheme,
  );
}
