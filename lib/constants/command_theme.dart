import 'package:flutter/material.dart';

/// "Command Center" palette for the IT Support / Administrator UI: a dark,
/// intelligence-console look with a terminal-green accent.
///
/// Employees keep the light theme; staff screens are wrapped in
/// [commandTheme] by the staff shell, and shared widgets read surface colors
/// through `context.pal` so they follow whichever theme they sit in.
abstract final class CC {
  // Surfaces
  static const bg = Color(0xFF070B12);
  static const sidebar = Color(0xFF0A111C);
  static const panel = Color(0xFF0C1320);
  static const panelHigh = Color(0xFF111B2B);
  static const terminal = Color(0xFF060A10);
  static const hover = Color(0xFF0E1828);
  static const track = Color(0xFF132033);

  // Lines
  static const line = Color(0xFF16243A);
  static const lineStrong = Color(0xFF1E3247);

  // Text (all pass 4.5:1 on [panel])
  static const ink = Color(0xFFE6EDF5);
  static const text = Color(0xFFB7C4D3);
  static const muted = Color(0xFF8FA0B5);
  static const faint = Color(0xFF7489A0);

  // Accents
  static const green = Color(0xFF3DDC97);
  static const greenSoft = Color(0xFF7FE7B8);
  static const greenBg = Color(0xFF0B1A12);
  static const greenLine = Color(0xFF1F4D36);
  static const red = Color(0xFFFF6B67);
  static const redSoft = Color(0xFFFF8E8B);
  static const redLine = Color(0xFF5B2A2A);
  static const amber = Color(0xFFF5B83D);
  static const blue = Color(0xFF5CC8FF);
  static const violet = Color(0xFFB69CFF);

  /// Bundled monospace face (assets/fonts/jetbrains_mono, SIL OFL 1.1).
  static const mono = 'JetBrainsMono';

  static const brand = 'ASSYAREF.DEV';

  static TextStyle monoStyle({
    double size = 12,
    FontWeight weight = FontWeight.w500,
    Color color = ink,
    double spacing = 1.2,
    double? height,
  }) => TextStyle(
    fontFamily: mono,
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: spacing,
    height: height,
  );
}

/// Surface colors that differ between the light employee UI and the dark
/// Command Center. Read with `context.pal`.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.ink,
    required this.muted,
    required this.border,
    required this.surface,
    required this.card,
    required this.track,
    required this.accent,
    required this.isCommand,
  });

  /// Primary text.
  final Color ink;

  /// Secondary text.
  final Color muted;

  /// Hairlines and card borders.
  final Color border;

  /// Page background / inset fills.
  final Color surface;

  /// Card and panel fill.
  final Color card;

  /// Empty part of progress bars and meters.
  final Color track;

  /// Brand accent for links and highlights.
  final Color accent;

  /// True inside the Command Center (staff) theme.
  final bool isCommand;

  /// A status / priority color made readable on this palette's surfaces:
  /// unchanged on light, lifted toward white on the dark console.
  Color tone(Color c) => isCommand ? Color.lerp(c, Colors.white, 0.35)! : c;

  static const light = Palette(
    ink: Color(0xFF1F2937),
    muted: Color(0xFF6B7280),
    border: Color(0xFFE5E7EB),
    surface: Color(0xFFF5F7FA),
    card: Colors.white,
    track: Color(0xFFEFF2F8),
    accent: Color(0xFF1976D2),
    isCommand: false,
  );

  static const command = Palette(
    ink: CC.ink,
    muted: CC.muted,
    border: CC.line,
    surface: CC.bg,
    card: CC.panel,
    track: CC.track,
    accent: CC.green,
    isCommand: true,
  );

  @override
  Palette copyWith({
    Color? ink,
    Color? muted,
    Color? border,
    Color? surface,
    Color? card,
    Color? track,
    Color? accent,
    bool? isCommand,
  }) => Palette(
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    border: border ?? this.border,
    surface: surface ?? this.surface,
    card: card ?? this.card,
    track: track ?? this.track,
    accent: accent ?? this.accent,
    isCommand: isCommand ?? this.isCommand,
  );

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    return Palette(
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      track: Color.lerp(track, other.track, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      isCommand: t < 0.5 ? isCommand : other.isCommand,
    );
  }
}

extension PaletteContext on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>() ?? Palette.light;
}

OutlineInputBorder _inputBorder(Color c, [double w = 1]) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(4),
  borderSide: BorderSide(color: c, width: w),
);

/// Dark theme for the IT Support / Administrator shell.
final ThemeData commandTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  primaryColor: CC.green,
  scaffoldBackgroundColor: CC.bg,
  canvasColor: CC.panel,
  extensions: const [Palette.command],
  colorScheme: const ColorScheme.dark(
    primary: CC.green,
    onPrimary: Color(0xFF03140C),
    primaryContainer: CC.greenBg,
    onPrimaryContainer: CC.greenSoft,
    secondary: CC.blue,
    onSecondary: Color(0xFF021420),
    tertiary: CC.amber,
    onTertiary: Color(0xFF1F1400),
    error: CC.red,
    onError: Color(0xFF1F0605),
    surface: CC.panel,
    onSurface: CC.ink,
    onSurfaceVariant: CC.muted,
    surfaceContainerLowest: CC.bg,
    surfaceContainerLow: CC.sidebar,
    surfaceContainer: CC.panel,
    surfaceContainerHigh: CC.panelHigh,
    surfaceContainerHighest: Color(0xFF16233A),
    outline: CC.lineStrong,
    outlineVariant: CC.line,
  ),
  cardTheme: CardThemeData(
    elevation: 0,
    color: CC.panel,
    surfaceTintColor: Colors.transparent,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: const BorderSide(color: CC.line),
    ),
  ),
  appBarTheme: AppBarTheme(
    backgroundColor: CC.bg,
    foregroundColor: CC.ink,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: false,
    scrolledUnderElevation: 0,
    titleTextStyle: CC.monoStyle(
      size: 17,
      weight: FontWeight.w700,
      spacing: 0.8,
    ),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: CC.panel,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
      side: const BorderSide(color: CC.lineStrong),
    ),
  ),
  popupMenuTheme: PopupMenuThemeData(
    color: CC.panelHigh,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: const BorderSide(color: CC.lineStrong),
    ),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: CC.panel,
    surfaceTintColor: Colors.transparent,
  ),
  snackBarTheme: SnackBarThemeData(
    backgroundColor: CC.panelHigh,
    contentTextStyle: const TextStyle(color: CC.ink),
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: const BorderSide(color: CC.greenLine),
    ),
  ),
  tooltipTheme: TooltipThemeData(
    decoration: BoxDecoration(
      color: CC.panelHigh,
      borderRadius: BorderRadius.circular(3),
      border: Border.all(color: CC.lineStrong),
    ),
    textStyle: const TextStyle(color: CC.ink, fontSize: 12),
  ),
  textTheme: TextTheme(
    displayLarge: CC.monoStyle(size: 32, weight: FontWeight.w700, spacing: 0.5),
    displayMedium: CC.monoStyle(
      size: 28,
      weight: FontWeight.w700,
      spacing: 0.5,
    ),
    headlineSmall: CC.monoStyle(
      size: 22,
      weight: FontWeight.w700,
      spacing: 0.5,
    ),
    titleLarge: const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: CC.ink,
    ),
    titleMedium: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: CC.ink,
    ),
    bodyLarge: const TextStyle(fontSize: 16, color: CC.ink),
    bodyMedium: const TextStyle(fontSize: 14, color: CC.text),
    bodySmall: const TextStyle(fontSize: 12, color: CC.muted),
    labelLarge: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: CC.ink,
    ),
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: CC.green,
      foregroundColor: const Color(0xFF03140C),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      elevation: 0,
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: CC.green,
      foregroundColor: const Color(0xFF03140C),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      elevation: 0,
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: CC.greenSoft,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      side: const BorderSide(color: CC.greenLine, width: 1.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(foregroundColor: CC.greenSoft),
  ),
  iconButtonTheme: IconButtonThemeData(
    style: IconButton.styleFrom(foregroundColor: CC.text),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: CC.sidebar,
    border: _inputBorder(CC.lineStrong),
    enabledBorder: _inputBorder(CC.lineStrong),
    focusedBorder: _inputBorder(CC.green, 1.6),
    errorBorder: _inputBorder(CC.red),
    focusedErrorBorder: _inputBorder(CC.red, 1.6),
    disabledBorder: _inputBorder(CC.line),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    labelStyle: const TextStyle(color: CC.muted, fontSize: 14),
    floatingLabelStyle: const TextStyle(color: CC.greenSoft),
    hintStyle: const TextStyle(color: CC.faint, fontSize: 14),
    prefixIconColor: CC.muted,
    suffixIconColor: CC.muted,
  ),
  chipTheme: ChipThemeData(
    backgroundColor: CC.panel,
    selectedColor: CC.greenBg,
    side: const BorderSide(color: CC.lineStrong),
    labelStyle: const TextStyle(color: CC.text, fontSize: 13),
    secondaryLabelStyle: const TextStyle(color: CC.greenSoft, fontSize: 13),
    checkmarkColor: CC.green,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
  ),
  segmentedButtonTheme: SegmentedButtonThemeData(
    style: SegmentedButton.styleFrom(
      backgroundColor: CC.panel,
      foregroundColor: CC.text,
      selectedBackgroundColor: CC.greenBg,
      selectedForegroundColor: CC.greenSoft,
      side: const BorderSide(color: CC.lineStrong),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
  ),
  tabBarTheme: const TabBarThemeData(
    labelColor: CC.greenSoft,
    unselectedLabelColor: CC.muted,
    indicatorColor: CC.green,
    dividerColor: CC.line,
  ),
  dividerTheme: const DividerThemeData(color: CC.line, space: 1, thickness: 1),
  listTileTheme: const ListTileThemeData(
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 0),
    dense: true,
    iconColor: CC.muted,
    textColor: CC.ink,
  ),
  progressIndicatorTheme: const ProgressIndicatorThemeData(
    color: CC.green,
    linearTrackColor: CC.track,
    circularTrackColor: CC.track,
  ),
  checkboxTheme: CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? CC.green : null,
    ),
    checkColor: WidgetStateProperty.all(const Color(0xFF03140C)),
    side: const BorderSide(color: CC.muted, width: 1.5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? CC.green : CC.muted,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? CC.greenLine : CC.track,
    ),
    trackOutlineColor: WidgetStateProperty.all(CC.lineStrong),
  ),
  radioTheme: RadioThemeData(
    fillColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? CC.green : CC.muted,
    ),
  ),
  dataTableTheme: DataTableThemeData(
    headingTextStyle: CC.monoStyle(size: 11, color: CC.faint, spacing: 1.4),
    dataTextStyle: const TextStyle(color: CC.ink, fontSize: 13),
    dividerThickness: 1,
    headingRowColor: WidgetStateProperty.all(CC.panel),
  ),
  drawerTheme: const DrawerThemeData(
    backgroundColor: CC.sidebar,
    surfaceTintColor: Colors.transparent,
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: CC.green,
    foregroundColor: const Color(0xFF03140C),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
  ),
);
