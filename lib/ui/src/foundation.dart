import 'package:flutter/material.dart';

/// The six accents stay constant across themes. Neutrals come from the
/// inherited color scheme so local surfaces and theme transitions still work.
abstract final class InkColors {
  static const green = Color(0xFF58CC02);
  static const blue = Color(0xFF1CB0F6);
  static const purple = Color(0xFFCE82FF);
  static const yellow = Color(0xFFFFC800);
  static const red = Color(0xFFFF4B4B);
  static const orange = Color(0xFFFF9600);

  static Color text(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;
  static Color muted(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;
  static Color line(BuildContext context) =>
      Theme.of(context).colorScheme.outlineVariant;
  static Color surface(BuildContext context) =>
      Theme.of(context).colorScheme.surface;

  static Color newWord(BuildContext context) => switch ((
    Theme.of(context).brightness,
    MediaQuery.highContrastOf(context),
  )) {
    (Brightness.dark, false) => purple,
    (Brightness.dark, true) => const Color(0xFFE6BDFF),
    (Brightness.light, false) => const Color(0xFF8744C4),
    (Brightness.light, true) => const Color(0xFF6B259F),
  };
}

// The side of each cap has its own saturated pigment, with no blurred shadow.
Color lipFor(Color fill) => switch (fill) {
  InkColors.green => const Color(0xFF46A302),
  InkColors.blue => const Color(0xFF1899D6),
  InkColors.purple => const Color(0xFFA568CC),
  InkColors.yellow => const Color(0xFFE5A400),
  InkColors.red => const Color(0xFFD33131),
  InkColors.orange => const Color(0xFFE57800),
  _ => Color.alphaBlend(const Color(0x33000000), fill),
};

// High-contrast text, keyboard focus and neutral/caller-supplied surfaces.
Color onAccent(Color fill) => switch (fill) {
  InkColors.green => const Color(0xFF153F00),
  InkColors.blue => const Color(0xFF00354F),
  InkColors.purple => const Color(0xFF40145B),
  InkColors.yellow => const Color(0xFF533B00),
  InkColors.red => const Color(0xFF3C0101),
  InkColors.orange => const Color(0xFF522000),
  _ => fill.computeLuminance() > 0.18 ? Colors.black : Colors.white,
};

// Match the Android path's default white lettering. Use a strong ink for
// high-contrast users and very light fills such as white or trophy gold.
Color accentLabel(BuildContext context, Color fill) {
  if (MediaQuery.highContrastOf(context)) return onAccent(fill);
  return switch (fill) {
    InkColors.green ||
    InkColors.blue ||
    InkColors.purple ||
    InkColors.red ||
    InkColors.orange => Colors.white,
    InkColors.yellow => onAccent(fill),
    _ => fill.computeLuminance() > 0.55 ? Colors.black : Colors.white,
  };
}

List<Shadow>? labelEdge(Color ink, Color lip) => ink == Colors.white
    ? [Shadow(color: lip, offset: const Offset(0, 0.65))]
    : null;

Color controlLine(BuildContext context) => MediaQuery.highContrastOf(context)
    ? InkColors.muted(context)
    : InkColors.line(context);

Color linkInk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF84D8FF)
    : const Color(0xFF006486);

bool reduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    MediaQuery.accessibleNavigationOf(context);

double fraction(double value) => value.isNaN ? 0 : value.clamp(0.0, 1.0);

// Flutter 3.35 does not apply FontWeight to the variable font axis on its own.
TextStyle nunito(
  double size,
  FontWeight weight, {
  Color? color,
  double height = 1.25,
  double spacing = 0,
}) => TextStyle(
  fontFamily: 'Nunito',
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation.weight(weight.value.toDouble())],
  height: height,
  letterSpacing: spacing,
  color: color,
);

ThemeData sendaTheme(Brightness brightness, {bool highContrast = false}) {
  final dark = brightness == Brightness.dark;
  final paper = dark ? const Color(0xFF131F24) : Colors.white;
  final ink = dark ? const Color(0xFFF1F7FB) : const Color(0xFF3C3C3C);
  final muted = dark ? const Color(0xFFB6C7D0) : const Color(0xFF5E686E);
  final line = dark ? const Color(0xFF37464F) : const Color(0xFFE5E5E5);
  final link = dark ? const Color(0xFF84D8FF) : const Color(0xFF006486);
  final scheme = (dark ? const ColorScheme.dark() : const ColorScheme.light())
      .copyWith(
        primary: InkColors.green,
        onPrimary: onAccent(InkColors.green),
        secondary: InkColors.blue,
        onSecondary: onAccent(InkColors.blue),
        tertiary: InkColors.purple,
        onTertiary: onAccent(InkColors.purple),
        error: InkColors.red,
        onError: onAccent(InkColors.red),
        surface: paper,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: muted,
        outlineVariant: line,
        surfaceTint: Colors.transparent,
      );
  final text = TextTheme(
    displayLarge: nunito(32, FontWeight.w900),
    displayMedium: nunito(32, FontWeight.w900),
    displaySmall: nunito(24, FontWeight.w900),
    headlineLarge: nunito(32, FontWeight.w900),
    headlineMedium: nunito(24, FontWeight.w900),
    headlineSmall: nunito(20, FontWeight.w900),
    titleLarge: nunito(20, FontWeight.w800),
    titleMedium: nunito(16, FontWeight.w800),
    titleSmall: nunito(14, FontWeight.w800),
    bodyLarge: nunito(16, FontWeight.w700, height: 1.4),
    bodyMedium: nunito(16, FontWeight.w600, height: 1.4),
    bodySmall: nunito(14, FontWeight.w600, height: 1.4),
    labelLarge: nunito(16, FontWeight.w900, spacing: 0.8),
    labelMedium: nunito(14, FontWeight.w800, spacing: 0.4),
    labelSmall: nunito(12, FontWeight.w800, spacing: 0.4),
  ).apply(bodyColor: ink, displayColor: ink);

  OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(width: 2, color: color),
  );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
    canvasColor: paper,
    dividerColor: line,
    disabledColor: muted,
    splashFactory: NoSplash.splashFactory,
    fontFamily: 'Nunito',
    textTheme: text,
    primaryTextTheme: text,
    iconTheme: IconThemeData(color: ink),
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      centerTitle: true,
      titleTextStyle: text.headlineSmall,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.disabled) ? muted : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) &&
                !states.contains(WidgetState.disabled)
            ? InkColors.green
            : line,
      ),
      trackOutlineColor: WidgetStatePropertyAll(
        highContrast ? muted : Colors.transparent,
      ),
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 2, space: 2),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      elevation: 0,
      titleTextStyle: text.headlineMedium,
      contentTextStyle: text.bodyLarge,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: link,
        textStyle: text.labelLarge,
        minimumSize: const Size(48, 48),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: inputBorder(line),
      enabledBorder: inputBorder(line),
      focusedBorder: inputBorder(InkColors.blue),
      errorBorder: inputBorder(InkColors.red),
      hintStyle: text.bodyMedium?.copyWith(color: muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: link,
      selectionColor: InkColors.blue.withValues(alpha: 0.25),
      selectionHandleColor: link,
    ),
  );
}
