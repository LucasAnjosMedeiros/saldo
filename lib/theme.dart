import 'package:flutter/material.dart';

const lime = Color(0xFFD9F279);
const onLime = Color(0xFF17352B);

/// Paleta semântica do app. Cada cor existe em uma versão clara e uma escura,
/// permitindo que os widgets consultem [BuildContext.palette] em vez de usar
/// cores fixas.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.green,
    required this.coral,
    required this.warning,
    required this.soft,
    required this.navSelected,
    required this.onGreen,
  });

  /// Fundo do app e preenchimento de campos.
  final Color canvas;

  /// Cartões, painéis, barras e diálogos.
  final Color surface;

  /// Texto e ícones principais.
  final Color ink;

  /// Texto e ícones secundários.
  final Color muted;

  /// Bordas, divisores e trilhas de progresso.
  final Color line;

  /// Cor de destaque principal.
  final Color green;

  /// Erros, vencidos e alertas.
  final Color coral;

  /// Status de atenção (pendente).
  final Color warning;

  /// Fundos suaves de destaque.
  final Color soft;

  /// Item selecionado na navegação.
  final Color navSelected;

  /// Texto/ícone sobre [green].
  final Color onGreen;

  static const light = AppPalette(
    canvas: Color(0xFFF5F7F8),
    surface: Colors.white,
    ink: Color(0xFF17352B),
    muted: Color(0xFF738079),
    line: Color(0xFFE5EBE8),
    green: Color(0xFF187451),
    coral: Color(0xFFBE5B42),
    warning: Color(0xFF98702B),
    soft: Color(0xFFEDF4E2),
    navSelected: Color(0xFFEDF5E4),
    onGreen: Colors.white,
  );

  static const dark = AppPalette(
    canvas: Color(0xFF0F1714),
    surface: Color(0xFF16211D),
    ink: Color(0xFFE8F0EB),
    muted: Color(0xFF93A29B),
    line: Color(0xFF2A3630),
    green: Color(0xFF6FD3A1),
    coral: Color(0xFFE8846B),
    warning: Color(0xFFE0B15B),
    soft: Color(0xFF1D2C25),
    navSelected: Color(0xFF21352B),
    onGreen: Color(0xFF062019),
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? ink,
    Color? muted,
    Color? line,
    Color? green,
    Color? coral,
    Color? warning,
    Color? soft,
    Color? navSelected,
    Color? onGreen,
  }) => AppPalette(
    canvas: canvas ?? this.canvas,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    line: line ?? this.line,
    green: green ?? this.green,
    coral: coral ?? this.coral,
    warning: warning ?? this.warning,
    soft: soft ?? this.soft,
    navSelected: navSelected ?? this.navSelected,
    onGreen: onGreen ?? this.onGreen,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      green: Color.lerp(green, other.green, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      navSelected: Color.lerp(navSelected, other.navSelected, t)!,
      onGreen: Color.lerp(onGreen, other.onGreen, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

ThemeData _buildTheme(AppPalette p, Brightness brightness) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: p.green,
    brightness: brightness,
    primary: p.green,
    onPrimary: p.onGreen,
    surface: p.surface,
    onSurface: p.ink,
    error: p.coral,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    fontFamily: 'Segoe UI',
  );
  return base.copyWith(
    scaffoldBackgroundColor: p.canvas,
    extensions: [p],
    textTheme: base.textTheme.copyWith(
      headlineLarge: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        color: p.ink,
        letterSpacing: -1.3,
      ),
      headlineMedium: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: p.ink,
        letterSpacing: -.7,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: p.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: p.ink,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: p.ink),
      bodyMedium: TextStyle(fontSize: 14, color: p.ink),
      bodySmall: TextStyle(fontSize: 12, color: p.muted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.canvas,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.line),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 19),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        side: BorderSide(color: p.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.navSelected,
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1),
    dialogTheme: DialogThemeData(backgroundColor: p.surface),
    popupMenuTheme: PopupMenuThemeData(color: p.surface),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.ink,
      contentTextStyle: TextStyle(color: p.canvas),
    ),
  );
}

final appTheme = _buildTheme(AppPalette.light, Brightness.light);
final darkAppTheme = _buildTheme(AppPalette.dark, Brightness.dark);

IconData categoryIcon(String category) => switch (category) {
  'Alimentação' => Icons.restaurant_rounded,
  'Moradia' => Icons.home_rounded,
  'Transporte' => Icons.directions_car_rounded,
  'Lazer' => Icons.sports_esports_rounded,
  'Saúde' => Icons.favorite_rounded,
  'Educação' => Icons.school_rounded,
  'Salário' => Icons.work_rounded,
  'Freelance' => Icons.laptop_mac_rounded,
  _ => Icons.grid_view_rounded,
};

Color categoryColor(String category) => switch (category) {
  'Alimentação' => const Color(0xFFB8833D),
  'Moradia' => const Color(0xFF187451),
  'Transporte' => const Color(0xFF617DAD),
  'Lazer' => const Color(0xFF9A78AF),
  'Saúde' => const Color(0xFFBE5B42),
  'Educação' => const Color(0xFF4C9C9C),
  _ => const Color(0xFF879566),
};
