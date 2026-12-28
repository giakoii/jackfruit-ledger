import 'package:flutter/material.dart';

class AppColors {
  // Bảng màu Sổ kế toán hiện đại: Xanh rêu trầm - Kem ấm - Vàng hổ phách - Đỏ đất
  static const Color mossDark = Color(0xFF244235);
  static const Color mossMid = Color(0xFF335947);
  static const Color mossSoft = Color(0xFFEAF2EE);

  static const Color creamBg = Color(0xFFF6F2E9);
  static const Color ivoryCard = Color(0xFFFFFDF9);
  static const Color creamTint = Color(0xFFF1ECE0);

  static const Color charcoalInk = Color(0xFF1E2420);
  static const Color mutedInk = Color(0xFF5D6760);
  static const Color dividerSoft = Color(0xFFE5DFD2);

  static const Color amberGold = Color(0xFFC98A2C);
  static const Color amberBg = Color(0xFFFAF1DF);

  static const Color emerald = Color(0xFF1E6F43);
  static const Color emeraldBg = Color(0xFFE6F4EC);

  static const Color terracotta = Color(0xFFB83B2A);
  static const Color terracottaBg = Color(0xFFFBEAE7);

  static const Color neutralBadgeBg = Color(0xFFECEAE3);
  static const Color neutralBadgeText = Color(0xFF555E58);

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: const Color(0xFF244235).withAlpha(20),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ];

  static List<BoxShadow> get dockShadow => [
        BoxShadow(
          color: const Color(0xFF244235).withAlpha(31),
          blurRadius: 24,
          offset: const Offset(0, -4),
        ),
      ];
}

class AppTheme {
  static const List<FontFeature> tabularNums = [FontFeature.tabularFigures()];

  static TextStyle numberStyle({
    double size = 22,
    FontWeight weight = FontWeight.w800,
    Color color = AppColors.charcoalInk,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: tabularNums,
      letterSpacing: -0.3,
    );
  }

  static ThemeData buildTheme() {
    final base = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.creamBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.mossDark,
        primary: AppColors.mossDark,
        secondary: AppColors.amberGold,
        error: AppColors.terracotta,
        surface: AppColors.ivoryCard,
      ),
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        headlineMedium: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: AppColors.charcoalInk,
        ),
        titleLarge: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: AppColors.charcoalInk,
        ),
        titleMedium: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.charcoalInk,
        ),
        bodyLarge: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          color: AppColors.charcoalInk,
          height: 1.35,
        ),
        bodyMedium: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: AppColors.mutedInk,
          height: 1.35,
        ),
        labelLarge: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.mossDark,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          elevation: 2,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.mossDark,
          minimumSize: const Size(0, 52),
          side: const BorderSide(color: AppColors.mossDark, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.creamBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.dividerSoft, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.dividerSoft, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.mossDark, width: 2),
        ),
        labelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.mutedInk,
        ),
        hintStyle: const TextStyle(
          fontSize: 16,
          color: AppColors.mutedInk,
        ),
      ),
    );
  }
}
