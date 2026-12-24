import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const Color _couleurPrincipale = Color(0xFF3F51B5);

  static ThemeData clair() => _theme(Brightness.light);

  static ThemeData sombre() => _theme(Brightness.dark);

  static ThemeData _theme(Brightness luminosite) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _couleurPrincipale,
        brightness: luminosite,
      ),
    );
  }
}
