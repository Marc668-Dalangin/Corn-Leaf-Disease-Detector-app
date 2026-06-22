import 'package:flutter/material.dart';

class AppTheme {
  static const Color brandGreen = Color(0xFF2F7F39);

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: brandGreen,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: brandGreen,
      foregroundColor: Colors.white,
      elevation: 2,
      centerTitle: true,
    ),
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: brandGreen,
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: const Color(0xFF0F1210),
    appBarTheme: AppBarTheme(
      backgroundColor: brandGreen,
      foregroundColor: Colors.white,
      elevation: 2,
      centerTitle: true,
    ),
  );
}
