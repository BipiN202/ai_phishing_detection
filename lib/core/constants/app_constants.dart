import 'package:flutter/material.dart';

class AppConstants {
  // Spacing
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;
  static const double paddingExtraLarge = 32.0;

  // Border radius
  static const double borderRadiusSmall = 8.0;
  static const double borderRadiusMedium = 12.0;
  static const double borderRadiusLarge = 16.0;

  // Animation durations
  static const Duration animationDurationShort = Duration(milliseconds: 200);
  static const Duration animationDurationMedium = Duration(milliseconds: 300);
  static const Duration animationDurationLong = Duration(milliseconds: 500);

  // App strings
  static const String appName = 'AI Phishing Detector';
  static const String tagline = 'Private AI Protection';

  // Risk levels
  static const String riskSafe = 'Safe';
  static const String riskPhishing = 'Phishing';

  // Colors for risk
  static const Color colorSafe = Color(0xFF4CAF50); // Green
  static const Color colorPhishing = Color(0xFFF44336); // Red
  static const Color colorWarning = Color(0xFFFF9800); // Orange

  // Icons
  static const IconData iconSafe = Icons.check_circle;
  static const IconData iconPhishing = Icons.warning;
  static const IconData iconScan = Icons.search;
  static const IconData iconHistory = Icons.history;
  static const IconData iconSettings = Icons.settings;
  static const IconData iconDashboard = Icons.dashboard;
}