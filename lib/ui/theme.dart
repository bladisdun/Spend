import 'package:flutter/material.dart';

/// Tokens de diseño. Toda la UI sale de aquí: no usar colores sueltos en pantallas.
class Tk {
  Tk._();

  // Neutros
  static const bg = Color(0xFFF2F2F5);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF111114);
  static const inkSoft = Color(0xFF5B5B66); // 6.6:1 sobre blanco
  static const line = Color(0xFFE6E6EB);
  static const chip = Color(0xFFF6F6F9);

  // Marca y semánticos
  static const pocket = Color(0xFF0B78C4); // blanco sobre este azul: 4.7:1
  static const income = Color(0xFF3DD68C);
  static const expense = Color(0xFFF0641E);
  static const incomeText = Color(0xFF127A4A); // texto sobre blanco
  static const expenseText = Color(0xFFC2410C);
  static const warn = Color(0xFFF59E0B);
  static const danger = Color(0xFFDC2626);
  static const ok = Color(0xFF16A34A);

  // Radios
  static const rTile = 18.0;
  static const rSheet = 32.0;

  // Espaciado (rejilla de 4)
  static const s1 = 4.0, s2 = 8.0, s3 = 12.0, s4 = 16.0, s5 = 20.0, s6 = 24.0, s8 = 32.0;

  static const minTouch = 48.0;

  static BoxDecoration tile({Color color = surface}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(rTile),
        border: Border.all(color: line),
      );
}

ThemeData buildTheme() {
  final base = ColorScheme.fromSeed(
    seedColor: Tk.pocket,
    brightness: Brightness.light,
  ).copyWith(
    primary: Tk.ink,
    onPrimary: Colors.white,
    surface: Tk.surface,
    onSurface: Tk.ink,
    outline: Tk.inkSoft,
    outlineVariant: Tk.line,
    error: Tk.danger,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    colorScheme: base,
    scaffoldBackgroundColor: Tk.bg,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Tk.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Tk.ink,
      titleTextStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: Tk.ink),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -1.2, height: 1.1),
      headlineMedium: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.8),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Tk.inkSoft),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Tk.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Tk.ink,
        minimumSize: const Size(Tk.minTouch, Tk.minTouch),
        textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans', fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Tk.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tk.rTile),
          borderSide: const BorderSide(color: Tk.line)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tk.rTile),
          borderSide: const BorderSide(color: Tk.line)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tk.rTile),
          borderSide: const BorderSide(color: Tk.ink, width: 2)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Tk.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Tk.ink,
      contentTextStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans', color: Colors.white, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Tk.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Tk.ink,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? Colors.white : Tk.inkSoft)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? Tk.ink : Tk.inkSoft)),
    ),
    dividerTheme: const DividerThemeData(color: Tk.line, space: 1, thickness: 1),
  );
}
