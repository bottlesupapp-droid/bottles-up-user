import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_tokens.dart';

/// The look of the BottlesUp customer app, built from the design tokens in [BuTokens] (the colours, corners and type of the app's web prototype).
///
/// [darkTheme] and [lightTheme] are built the same way from the two sets of tokens; the app shows the one the phone is set to.
class AppTheme {
  AppTheme._();

  /// The family name of the bundled Inter font (declared in pubspec.yaml), so text looks the same on every phone from the first frame.
  static const String fontFamily = 'Inter';

  static ThemeData get darkTheme => _build(BuTokens.dark, Brightness.dark);

  static ThemeData get lightTheme => _build(BuTokens.light, Brightness.light);

  /// The clock and battery at the top of the screen: light on a dark page, dark on a light one. (A screen with an app bar sets this itself.)
  static SystemUiOverlayStyle statusBar(Brightness page) => SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: page == Brightness.dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: page,
      );

  static ThemeData _build(BuTokens t, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final text = _textTheme(t);
    // Words and icons on a filled accent: near-black on the bright dark-look colours, white on the deeper light-look ones.
    final onAccent = dark ? t.onOrange : Colors.white;
    final scheme = (dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
      // Screens use `primary` for words as often as for fills, so on light it is the deeper orange. Buttons keep the brand orange (below).
      primary: t.orangeText,
      onPrimary: onAccent,
      primaryContainer: t.orangeWash,
      onPrimaryContainer: t.orangeSoft,
      secondary: t.orangeSoft,
      onSecondary: onAccent,
      secondaryContainer: t.raised,
      onSecondaryContainer: t.ink,
      tertiary: t.amber,
      onTertiary: onAccent,
      tertiaryContainer: t.amber.withValues(alpha: 0.16),
      onTertiaryContainer: t.amber,
      error: t.red,
      onError: onAccent,
      errorContainer: t.red.withValues(alpha: 0.16),
      onErrorContainer: t.red,
      surface: t.panel,
      onSurface: t.ink,
      onSurfaceVariant: t.muted,
      surfaceContainerLowest: t.bg,
      surfaceContainerLow: t.panel,
      surfaceContainer: t.panel,
      surfaceContainerHigh: t.panel2,
      surfaceContainerHighest: t.raised,
      outline: t.line,
      outlineVariant: t.line,
      inverseSurface: t.ink,
      onInverseSurface: t.bg,
      surfaceTint: Colors.transparent,
      shadow: Colors.black,
      scrim: Colors.black,
    );

    final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(BuRadius.control));
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(BuRadius.control), borderSide: BorderSide(color: color, width: width));

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      primaryTextTheme: text,
      scaffoldBackgroundColor: t.bg,
      canvasColor: t.panel,
      cardColor: t.panel,
      dividerColor: t.line,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      extensions: [t],
      iconTheme: IconThemeData(color: t.ink, size: 24),
      appBarTheme: AppBarTheme(
        backgroundColor: t.bg,
        foregroundColor: t.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: t.ink, size: 24),
      ),
      cardTheme: CardThemeData(
        color: t.panel,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black,
        elevation: 0,
        margin: const EdgeInsets.all(BuSpace.s),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BuRadius.card),
          side: BorderSide(color: t.hairline),
        ),
      ),
      dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: t.ink,
        textColor: t.ink,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: t.muted),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BuRadius.control)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.orange,
          foregroundColor: t.onOrange,
          disabledBackgroundColor: t.raised,
          disabledForegroundColor: t.muted,
          minimumSize: const Size(64, 48),
          shape: controlShape,
          textStyle: text.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.orange,
          foregroundColor: t.onOrange,
          disabledBackgroundColor: t.raised,
          disabledForegroundColor: t.muted,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          minimumSize: const Size(64, 48),
          shape: controlShape,
          textStyle: text.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.ink,
          disabledForegroundColor: t.muted,
          side: BorderSide(color: t.line),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          minimumSize: const Size(64, 48),
          shape: controlShape,
          textStyle: text.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.orangeSoft,
          disabledForegroundColor: t.muted,
          shape: controlShape,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: t.ink, shape: controlShape),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.orange,
        foregroundColor: t.onOrange,
        elevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BuRadius.card)),
        extendedTextStyle: text.labelLarge?.copyWith(fontSize: 15),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.panel,
        contentPadding: const EdgeInsets.symmetric(horizontal: BuSpace.l, vertical: BuSpace.l),
        hintStyle: text.bodyMedium?.copyWith(color: t.muted),
        labelStyle: text.bodyMedium?.copyWith(color: t.muted),
        floatingLabelStyle: text.bodySmall?.copyWith(color: t.orangeSoft),
        helperStyle: text.bodySmall,
        errorStyle: text.bodySmall?.copyWith(color: t.red),
        prefixIconColor: t.muted,
        suffixIconColor: t.muted,
        border: border(t.line),
        enabledBorder: border(t.line),
        focusedBorder: border(t.orange, 1.5),
        errorBorder: border(t.red),
        focusedErrorBorder: border(t.red, 1.5),
        disabledBorder: border(t.line.withValues(alpha: 0.5)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: t.orange,
        disabledColor: Colors.transparent,
        side: BorderSide(color: t.line),
        shape: const StadiumBorder(),
        labelStyle: text.labelMedium?.copyWith(color: t.muted),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: t.onOrange),
        checkmarkColor: t.onOrange,
        iconTheme: IconThemeData(color: t.muted, size: 18),
        padding: const EdgeInsets.symmetric(horizontal: BuSpace.s, vertical: BuSpace.xs),
        showCheckmark: false,
        elevation: 0,
        pressElevation: 0,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? t.raised : t.panel),
          foregroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? t.ink : t.muted),
          side: WidgetStatePropertyAll(BorderSide(color: t.line)),
          shape: WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(text.labelMedium),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: t.ink,
        unselectedLabelColor: t.muted,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
        indicatorColor: t.orange,
        dividerColor: t.line,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : t.soft),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? t.orange : t.raised),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? t.orange : Colors.transparent),
        checkColor: WidgetStatePropertyAll(t.onOrange),
        side: BorderSide(color: t.muted, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? t.orange : t.muted),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: t.orange, linearTrackColor: t.line, circularTrackColor: t.line),
      sliderTheme: SliderThemeData(activeTrackColor: t.orange, thumbColor: t.orange, inactiveTrackColor: t.line),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: t.bar,
        elevation: 0,
        selectedItemColor: t.orangeText,
        unselectedItemColor: t.muted,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.bar,
        indicatorColor: t.orangeWash,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.panel,
        modalBackgroundColor: t.panel,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: t.line,
        constraints: const BoxConstraints(maxWidth: double.infinity),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(BuRadius.sheet))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.panel,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BuRadius.card), side: BorderSide(color: t.hairline)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: t.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: t.bg, fontWeight: FontWeight.w600),
        actionTextColor: t.orange,
        behavior: SnackBarBehavior.floating,
        shape: controlShape,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.panel2,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BuRadius.control), side: BorderSide(color: t.line)),
        textStyle: text.bodyMedium?.copyWith(color: t.ink),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(BuRadius.tile)),
        textStyle: text.bodySmall?.copyWith(color: t.ink),
      ),
    );
  }

  /// The type scale: Inter, with the prototype's weights (700 and 800 for headings) and tight tracking on large sizes. Titles are ink, body text a
  /// soft grey, captions muted. The sizes stay close to what the app had, so no screen's layout moves.
  static TextTheme _textTheme(BuTokens t) {
    TextStyle s(double size, FontWeight weight, {double? tracking, double? height, Color? color}) => TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          fontWeight: weight,
          letterSpacing: tracking,
          height: height,
          color: color ?? t.ink,
        );
    return TextTheme(
      displayLarge: s(32, FontWeight.w800, tracking: -1.4, height: 1.1),
      displayMedium: s(29, FontWeight.w800, tracking: -1.25, height: 1.08),
      displaySmall: s(24, FontWeight.w800, tracking: -1, height: 1.15),
      headlineLarge: s(22, FontWeight.w700, tracking: -0.7, height: 1.2),
      headlineMedium: s(20, FontWeight.w700, tracking: -0.5, height: 1.2),
      headlineSmall: s(18, FontWeight.w700, tracking: -0.3, height: 1.25),
      titleLarge: s(17, FontWeight.w700, height: 1.25),
      titleMedium: s(15, FontWeight.w700, height: 1.3),
      titleSmall: s(13, FontWeight.w600, height: 1.3, color: t.muted),
      bodyLarge: s(16, FontWeight.w400, height: 1.5),
      bodyMedium: s(14, FontWeight.w400, height: 1.55, color: t.soft),
      bodySmall: s(12, FontWeight.w400, height: 1.45, color: t.muted),
      labelLarge: s(14, FontWeight.w700),
      labelMedium: s(12, FontWeight.w600, color: t.muted),
      labelSmall: s(11, FontWeight.w600, tracking: 0.3, color: t.muted),
    );
  }
}
