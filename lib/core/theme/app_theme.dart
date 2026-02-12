import 'package:flutter/material.dart';

class AppTheme {
  // New Palette
  static const Color primaryBlue = Color(0xFF5B67CA);
  static const Color accentPurple = Color(0xFF8E44AD);
  static const Color accentCyan = Color(0xFF3498DB);
  static const Color bgLight = Color(0xFFF0F2FA); // Soft Lavender/Blue mix
  static const Color bgDark = Color(0xFF1A1B2E); // Deep Navy

  static const Color statusGreen = Color(0xFF2ECC71);
  static const Color statusRed = Color(0xFFE74C3C);
  
  // Light Theme
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: bgLight,
      colorScheme: const ColorScheme.light(
        primary: primaryBlue,
        onPrimary: Colors.white,
        secondary: accentPurple,
        onSecondary: Colors.white,
        tertiary: accentCyan,
        error: statusRed,
        surface: Colors.white, // Will be overridden by Glass effects often
        onSurface: Color(0xFF2D3142), // Dark Blue Grey
        surfaceContainerHighest: Color(0xFFE8EAF6),
        onSurfaceVariant: Color(0xFF5C5F7A),
        outline: Color(0xFFB0B3C7),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: Color(0xFF2D3142),
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: Color(0xFF2D3142)),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2D3142),
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2D3142),
        ),
        titleLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Color(0xFF2D3142),
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          color: Color(0xFF2D3142),
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: Color(0xFF5C5F7A),
        ),
      ),
    );
  }

  // Dark Theme (Deep Navy Glass)
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF7C87E8), // Lighter Blue
        onPrimary: Colors.white,
        secondary: Color(0xFFA569BD), // Lighter Purple
        onSecondary: Colors.white,
        tertiary: Color(0xFF5DADE2),
        error: Color(0xFFEF5350),
        surface: Color(0xFF252741),
        onSurface: Colors.white,
        surfaceContainerHighest: Color(0xFF2F3252),
        onSurfaceVariant: Colors.white70,
        outline: Color(0xFF4A4E69),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          color: Colors.white,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: Colors.white70,
        ),
      ),
    );
  }
}
