import 'package:flutter/material.dart';

/// Identité visuelle d'EventFlow : violet dégradé (inspiré des maquettes
/// Zenesys / Brella), cartes blanches arrondies, accent orange, mode sombre.
class Marque {
  Marque._();

  static const violet = Color(0xFF6D28D9);
  static const violetClair = Color(0xFF8B5CF6);
  static const violetFonce = Color(0xFF3B0F7A);
  static const orange = Color(0xFFFF8A3D);
  static const fondClair = Color(0xFFF6F3FF);
  static const fondSombre = Color(0xFF0E0A1F);
  static const surfaceSombre = Color(0xFF1B1535);

  static const degrade = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8B5CF6), Color(0xFF4C1D95)],
  );
}

ThemeData appTheme() => _theme(Brightness.light);

ThemeData appThemeSombre() => _theme(Brightness.dark);

ThemeData _theme(Brightness luminosite) {
  final sombre = luminosite == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Marque.violet,
    brightness: luminosite,
  ).copyWith(
    primary: sombre ? Marque.violetClair : Marque.violet,
    secondary: Marque.orange,
    surface: sombre ? Marque.surfaceSombre : Colors.white,
  );
  final fond = sombre ? Marque.fondSombre : Marque.fondClair;
  final rayon14 = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    brightness: luminosite,
    colorScheme: scheme,
    scaffoldBackgroundColor: fond,
    appBarTheme: AppBarTheme(
      backgroundColor: fond,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: sombre ? 0 : 2,
      shadowColor: Colors.black26,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: rayon14,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: rayon14,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: rayon14,
        borderSide: BorderSide(color: scheme.primary, width: 1.8),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: rayon14),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: rayon14),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      backgroundColor: scheme.surface,
      selectedColor: scheme.primary,
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: TextStyle(color: scheme.onSurface),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primary.withValues(alpha: 0.15),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: rayon14),
    ),
  );
}
