import 'package:flutter/material.dart';

class AppColors {
  static const Color mutedBlue = Color(0xFF4A90E2);
  static const Color offWhite = Color(0xFFF5F5F7);
  static const Color deepDark = Color(0xFF0D1B2A);
  static const Color darkCharcoal = Color(0xFF1B263B);
  static const Color sageGreen = Color(0xFF81C784);
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: AppColors.mutedBlue,
      scaffoldBackgroundColor: AppColors.offWhite,
      colorScheme: const ColorScheme.light(
        primary: AppColors.mutedBlue,
        surface: Colors.white,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: AppColors.mutedBlue,
      scaffoldBackgroundColor: AppColors.deepDark,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.mutedBlue,
        surface: AppColors.darkCharcoal,
      ),
    );
  }
}
