import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const primary = Color(0xFF2BCC7C);
  static final primaryHover = _mix(primary, Colors.white, 0.14);
  static final primaryActive = _mix(primary, Colors.black, 0.12);
  static const primarySoft = Color(0x292BCC7C);

  static const darkBg = Color(0xFF111111);
  static const darkBgMetallic1 = Color(0xFF151515);
  static const darkBgMetallic2 = Color(0xFF171717);
  static const darkBgMetallic3 = Color(0xFF1A1A1A);
  static const darkSurface = Color(0xFF161616);
  static const darkSurfaceElevated = Color(0xFF1F1F1F);
  static const darkSurfaceSubtle = Color(0xFF0F0F0F);
  static const darkSurface1 = Color(0xFF181818);
  static const darkSurface2 = Color(0xFF222222);
  static const darkField = Color(0xFF1E1E1E);
  static const darkFieldHover = Color(0xFF242424);
  static const darkFieldActive = Color(0xFF282828);
  static const darkBorder = Color(0x21FFFFFF);
  static const darkBorderStrong = Color(0x33FFFFFF);
  static const darkTextPrimary = Color(0xFFF9FDF9);
  static const darkTextSecondary = Color(0xFFCCD3CC);
  static const darkTextMuted = Color(0xFFAAB2AA);

  static const lightBg = Color(0xFFF6F7F5);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceSubtle = Color(0xFFF3F4F1);
  static const lightSurface1 = Color(0xFFFAFBF9);
  static const lightSurface2 = Color(0xFFF0F2EF);
  static const lightField = Color(0xFFFFFFFF);
  static const lightBorder = Color(0x1A0F1410);
  static const lightBorderStrong = Color(0x330F1410);
  static const lightTextPrimary = Color(0xFF0F1410);
  static const lightTextSecondary = Color(0xFF4A524A);
  static const lightTextMuted = Color(0xFF6B746B);

  static const success = Color(0xFF2BCC7C);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFF87171);
  static const info = Color(0xFF38BDF8);

  static const successSoft = Color(0x242BCC7C);
  static const warningSoft = Color(0x1FF59E0B);
  static const dangerSoft = Color(0x1FF87171);
  static const infoSoft = Color(0x1F38BDF8);

  static const cardGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF262626), Color(0xFF202020), Color(0xFF1C1C1C)],
  );

  static const cardGradientLight = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), Color(0xFFF8F9F7), Color(0xFFF3F4F1)],
  );

  static LinearGradient primaryButtonGradient = LinearGradient(
    begin: const Alignment(-0.8, -1),
    end: const Alignment(0.8, 1),
    colors: [
      _mix(primary, Colors.white, 0.08),
      _mix(primary, Colors.black, 0.12),
      _mix(primary, Colors.black, 0.32),
    ],
  );

  static Color _mix(Color a, Color b, double t) {
    return Color.lerp(a, b, t) ?? a;
  }
}
