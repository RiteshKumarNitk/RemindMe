import 'package:flutter/material.dart';

/// DoseWise design system.
///
/// Calm, clinical and legible — built for older users:
///  * one brand hue (deep teal, from the logo) on a soft off-white canvas;
///  * white cards with hairline borders instead of heavy shadows;
///  * a slightly enlarged type scale (body text is never below 13 sp) that
///    still scales with the system font-size setting;
///  * a fixed status palette (taken / missed / pending / skipped) that is
///    always paired with an icon and a label, never colour alone.
class AppTheme {
  AppTheme._();

  // Brand
  static const Color brandTeal = Color(0xFF0E6E75);
  static const Color brandNavy = Color(0xFF102A35);

  static ThemeData light() => _base(_lightScheme, canvas: const Color(0xFFF3F6F5));

  static ThemeData dark() => _base(_darkScheme, canvas: const Color(0xFF0D1517));

  static final ColorScheme _lightScheme = ColorScheme.fromSeed(
    seedColor: brandTeal,
    brightness: Brightness.light,
  ).copyWith(
    primary: brandTeal,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFCFEDEA),
    onPrimaryContainer: const Color(0xFF00363B),
    secondary: const Color(0xFF4A6366),
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFDDE9E8),
    onSecondaryContainer: const Color(0xFF061F22),
    tertiary: const Color(0xFF2F5D8A),
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFD8E6F6),
    onTertiaryContainer: const Color(0xFF0B2A47),
    error: const Color(0xFFB42318),
    onError: Colors.white,
    errorContainer: const Color(0xFFFDE8E5),
    onErrorContainer: const Color(0xFF7A1A10),
    surface: Colors.white,
    onSurface: brandNavy,
    onSurfaceVariant: const Color(0xFF4A5B60),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: const Color(0xFFF6F9F8),
    surfaceContainer: const Color(0xFFEFF4F3),
    surfaceContainerHigh: const Color(0xFFE8EFEE),
    surfaceContainerHighest: const Color(0xFFE0E8E7),
    outline: const Color(0xFF6F8084),
    outlineVariant: const Color(0xFFD6E0DE),
    inverseSurface: const Color(0xFF1C2C31),
    onInverseSurface: const Color(0xFFEAF2F1),
    inversePrimary: const Color(0xFF7FD6CD),
    surfaceTint: Colors.transparent,
  );

  static final ColorScheme _darkScheme = ColorScheme.fromSeed(
    seedColor: brandTeal,
    brightness: Brightness.dark,
  ).copyWith(
    primary: const Color(0xFF74D3C9),
    onPrimary: const Color(0xFF00363A),
    primaryContainer: const Color(0xFF0B4F55),
    onPrimaryContainer: const Color(0xFFC2F0EA),
    secondary: const Color(0xFFB1CCCB),
    onSecondary: const Color(0xFF1B3436),
    secondaryContainer: const Color(0xFF2A4245),
    onSecondaryContainer: const Color(0xFFCDE8E7),
    tertiary: const Color(0xFFA6C8EE),
    onTertiary: const Color(0xFF0B2A47),
    tertiaryContainer: const Color(0xFF22476C),
    onTertiaryContainer: const Color(0xFFD8E6F6),
    error: const Color(0xFFFF8A7A),
    onError: const Color(0xFF5C0F06),
    errorContainer: const Color(0xFF5A1D16),
    onErrorContainer: const Color(0xFFFFDAD4),
    surface: const Color(0xFF162125),
    onSurface: const Color(0xFFE3ECEB),
    onSurfaceVariant: const Color(0xFFB3C3C4),
    surfaceContainerLowest: const Color(0xFF111A1D),
    surfaceContainerLow: const Color(0xFF19252A),
    surfaceContainer: const Color(0xFF1D2A2F),
    surfaceContainerHigh: const Color(0xFF233237),
    surfaceContainerHighest: const Color(0xFF2B3B40),
    outline: const Color(0xFF8A9B9E),
    outlineVariant: const Color(0xFF2E3F44),
    inverseSurface: const Color(0xFFE3ECEB),
    onInverseSurface: const Color(0xFF1C2C31),
    inversePrimary: brandTeal,
    surfaceTint: Colors.transparent,
  );

  static ThemeData _base(ColorScheme scheme, {required Color canvas}) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = _textTheme(base.textTheme);
    final radius16 = BorderRadius.circular(16);

    final filledStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(64, 56)),
      textStyle: WidgetStatePropertyAll(
        text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 17),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: radius16),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
      elevation: const WidgetStatePropertyAll(0),
    );

    final outlinedStyle = filledStyle.copyWith(
      side: WidgetStateProperty.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.disabled)
              ? scheme.outlineVariant
              : scheme.outline.withValues(alpha: 0.6),
          width: 1.5,
        ),
      ),
      foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
    );

    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      textTheme: text,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        elevation: 0,
        toolbarHeight: 64,
        titleSpacing: 20,
        titleTextStyle: text.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface, size: 26),
        actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 26),
      ),
      filledButtonTheme: FilledButtonThemeData(style: filledStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: filledStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: outlinedStyle),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
          textStyle: WidgetStatePropertyAll(
            text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: radius16),
          ),
        ),
      ),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(48, 48)),
          iconSize: WidgetStatePropertyAll(26),
          visualDensity: VisualDensity.standard,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        focusElevation: 3,
        hoverElevation: 4,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        extendedTextStyle: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 17,
        ),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 22),
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 60),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        elevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            fontSize: 14,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        minVerticalPadding: 12,
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: text.titleMedium?.copyWith(color: scheme.onSurface),
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        shape: RoundedRectangleBorder(borderRadius: radius16),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.outline,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : scheme.outline,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      chipTheme: base.chipTheme.copyWith(
        labelStyle: text.labelLarge?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: text.labelLarge?.copyWith(
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
        backgroundColor: scheme.surface,
        selectedColor: scheme.primaryContainer,
        checkmarkColor: scheme.onPrimaryContainer,
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.outlineVariant,
            width: states.contains(WidgetState.selected) ? 1.5 : 1.2,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        showCheckmark: true,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 52)),
          textStyle: WidgetStatePropertyAll(
            text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.primaryContainer
                : scheme.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurface,
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant, width: 1.2),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: radius16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.outlineVariant, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.outlineVariant, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        labelStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: text.bodyLarge?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: text.bodyLarge?.copyWith(color: scheme.outline),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: text.headlineSmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: text.bodyLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: text.bodyLarge,
        shape: RoundedRectangleBorder(borderRadius: radius16),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        actionTextColor: scheme.inversePrimary,
        contentTextStyle: text.bodyLarge?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(borderRadius: radius16),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  /// Material 3 type scale with explicit sizes.
  ///
  /// `ThemeData.textTheme` only carries colours — sizes are normally merged in
  /// later by `Theme.of`. Component themes (app bar, dialog, nav bar) copy
  /// styles straight from it, so without explicit geometry their titles fall
  /// back to 14 px. Merging the 2021 geometry first fixes that.
  static TextTheme _textTheme(TextTheme colours) {
    final t = Typography.englishLike2021.merge(colours);
    return t.copyWith(
      displaySmall: t.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        height: 1.12,
        letterSpacing: -0.5,
      ),
      headlineLarge: t.headlineLarge?.copyWith(
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.4,
      ),
      headlineMedium: t.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        height: 1.18,
        letterSpacing: -0.3,
      ),
      headlineSmall: t.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.2,
      ),
      titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: t.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 1.3,
      ),
      titleSmall: t.titleSmall?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
      bodyLarge: t.bodyLarge?.copyWith(
        fontSize: 17,
        height: 1.45,
        letterSpacing: 0.1,
      ),
      bodyMedium: t.bodyMedium?.copyWith(
        fontSize: 15,
        height: 1.45,
        letterSpacing: 0.1,
      ),
      bodySmall: t.bodySmall?.copyWith(
        fontSize: 13,
        height: 1.4,
        letterSpacing: 0.1,
      ),
      labelLarge: t.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      labelMedium: t.labelMedium?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
      labelSmall: t.labelSmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
      ),
    );
  }
}

/// Semantic colours that are not part of [ColorScheme].
extension AppThemeX on ThemeData {
  bool get _dark => brightness == Brightness.dark;

  /// Warm accent, used sparingly (streaks, highlights).
  Color get accentColor =>
      _dark ? const Color(0xFFFFB374) : const Color(0xFFC2560C);

  /// Soft background for accented surfaces.
  Color get accentContainer =>
      _dark ? const Color(0xFF4A2A12) : const Color(0xFFFFEDDC);

  /// Deep teal gradient for the "Next dose" hero card.
  List<Color> get doseGradient => _dark
      ? const [Color(0xFF0B4F55), Color(0xFF0F676A)]
      : const [Color(0xFF0A5560), Color(0xFF0F7A7B)];

  /// Red gradient for a dose that is due now.
  List<Color> get doseDueGradient => _dark
      ? const [Color(0xFF8E1E14), Color(0xFFB3261E)]
      : const [Color(0xFFB42318), Color(0xFFD8402C)];

  /// Taken.
  Color get successColor =>
      _dark ? const Color(0xFF7DD99A) : const Color(0xFF1A7F3C);
  Color get successContainer =>
      _dark ? const Color(0xFF173A24) : const Color(0xFFE2F4E7);

  /// Pending / upcoming / snoozed.
  Color get pendingColor =>
      _dark ? const Color(0xFFF6C66B) : const Color(0xFF8F5200);
  Color get pendingContainer =>
      _dark ? const Color(0xFF3D2E10) : const Color(0xFFFFF1D6);

  /// Missed.
  Color get missedColor => colorScheme.error;
  Color get missedContainer => colorScheme.errorContainer;

  /// Skipped.
  Color get skippedColor =>
      _dark ? const Color(0xFFA9B6B9) : const Color(0xFF5A6A6F);
  Color get skippedContainer =>
      _dark ? const Color(0xFF263236) : const Color(0xFFEDF1F1);
}
