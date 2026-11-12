import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_theme.dart';

enum AppThemeId {
  original,
  blackGold,
  oceanBlue,
  forestGreen,
  purplePremium,
  cleanLight,
}

class AppThemeSpec {
  const AppThemeSpec({
    required this.id,
    required this.name,
    required this.description,
    required this.preferredBrightness,
    required this.light,
    required this.dark,
    this.applyPreferredMode = true,
  });

  final AppThemeId id;
  final String name;
  final String description;
  final Brightness preferredBrightness;
  final AppPalette light;
  final AppPalette dark;
  final bool applyPreferredMode;

  AppPalette palette(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  ThemeData theme(Brightness brightness) => AppTheme.build(palette(brightness));
}

class AppThemeCatalog {
  AppThemeCatalog._();

  static final List<AppThemeSpec> all = [
    _original,
    _blackGold,
    _oceanBlue,
    _forestGreen,
    _purplePremium,
    _cleanLight,
  ];

  static AppThemeSpec byId(AppThemeId id) =>
      all.firstWhere((spec) => spec.id == id, orElse: () => _original);

  static AppThemeSpec get originalTheme => _original;

  static final AppThemeSpec _original = AppThemeSpec(
    id: AppThemeId.original,
    name: 'Original',
    description:
        'A identidade HALMEX: verde vibrante com base escura e superfícies metálicas.',
    preferredBrightness: Brightness.dark,
    applyPreferredMode: false,
    light: _palette(
      brightness: Brightness.light,
      primary: const Color(0xFF2BCC7C),
      onPrimary: Colors.white,
      secondary: const Color(0xFF1F9D63),
      onSecondary: Colors.white,
      background: const Color(0xFFF6F7F5),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFFFFFFF),
      surfaceSubtle: const Color(0xFFF3F4F1),
      surfaceAlt: const Color(0xFFFAFBF9),
      field: const Color(0xFFFFFFFF),
      border: const Color(0x1A0F1410),
      borderStrong: const Color(0x330F1410),
      textPrimary: const Color(0xFF0F1410),
      textSecondary: const Color(0xFF4A524A),
      textMuted: const Color(0xFF6B746B),
      success: const Color(0xFF2BCC7C),
      successSoft: const Color(0x242BCC7C),
      warning: const Color(0xFFF59E0B),
      warningSoft: const Color(0x1FF59E0B),
      danger: const Color(0xFFF87171),
      dangerSoft: const Color(0x1FF87171),
      onDanger: Colors.black,
      info: const Color(0xFF38BDF8),
      infoSoft: const Color(0x1F38BDF8),
      backgroundGradient: const [
        Color(0xFFF0F1EE),
        Color(0xFFF6F7F5),
        Color(0xFFEEF0EC),
      ],
      cardGradient: const [
        Color(0xFFFFFFFF),
        Color(0xFFF8F9F7),
        Color(0xFFF3F4F1),
      ],
      primaryGradient: [
        _mix(const Color(0xFF2BCC7C), Colors.white, 0.08),
        _mix(const Color(0xFF2BCC7C), Colors.black, 0.12),
        _mix(const Color(0xFF2BCC7C), Colors.black, 0.32),
      ],
      shadow: const Color(0xFF0F1410),
    ),
    dark: _palette(
      brightness: Brightness.dark,
      primary: const Color(0xFF2BCC7C),
      onPrimary: Colors.white,
      secondary: const Color(0xFF1F9D63),
      onSecondary: Colors.white,
      background: const Color(0xFF111111),
      surface: const Color(0xFF161616),
      surfaceElevated: const Color(0xFF1F1F1F),
      surfaceSubtle: const Color(0xFF0F0F0F),
      surfaceAlt: const Color(0xFF0F0F0F),
      field: const Color(0xFF1E1E1E),
      border: const Color(0x21FFFFFF),
      borderStrong: const Color(0x33FFFFFF),
      textPrimary: const Color(0xFFF9FDF9),
      textSecondary: const Color(0xFFCCD3CC),
      textMuted: const Color(0xFFAAB2AA),
      success: const Color(0xFF2BCC7C),
      successSoft: const Color(0x242BCC7C),
      warning: const Color(0xFFF59E0B),
      warningSoft: const Color(0x1FF59E0B),
      danger: const Color(0xFFF87171),
      dangerSoft: const Color(0x1FF87171),
      onDanger: Colors.black,
      info: const Color(0xFF38BDF8),
      infoSoft: const Color(0x1F38BDF8),
      backgroundGradient: const [
        Color(0xFF151515),
        Color(0xFF111111),
        Color(0xFF0E0E0E),
      ],
      cardGradient: const [
        Color(0xFF262626),
        Color(0xFF202020),
        Color(0xFF1C1C1C),
      ],
      primaryGradient: [
        _mix(const Color(0xFF2BCC7C), Colors.white, 0.08),
        _mix(const Color(0xFF2BCC7C), Colors.black, 0.12),
        _mix(const Color(0xFF2BCC7C), Colors.black, 0.32),
      ],
      shadow: Colors.black,
    ),
  );

  static final AppThemeSpec _blackGold = AppThemeSpec(
    id: AppThemeId.blackGold,
    name: 'Preto e Dourado',
    description:
        'Preto profundo, grafite e dourado premium com acabamento sofisticado.',
    preferredBrightness: Brightness.dark,
    light: _palette(
      brightness: Brightness.light,
      primary: const Color(0xFF8A6A14),
      onPrimary: const Color(0xFFFFF9E8),
      secondary: const Color(0xFF4A3A0E),
      onSecondary: Colors.white,
      background: const Color(0xFFFBF8F0),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFFFFFFF),
      surfaceSubtle: const Color(0xFFF4EFE2),
      surfaceAlt: const Color(0xFFF8F3E8),
      field: const Color(0xFFFFFFFF),
      border: const Color(0xFFE6DDC7),
      borderStrong: const Color(0xFFCDBF9F),
      textPrimary: const Color(0xFF1A160D),
      textSecondary: const Color(0xFF4E4636),
      textMuted: const Color(0xFF746A55),
      shadow: const Color(0xFF3B2F14),
    ),
    dark: _palette(
      brightness: Brightness.dark,
      primary: const Color(0xFFD4AF37),
      onPrimary: const Color(0xFF171204),
      secondary: const Color(0xFFB08D57),
      onSecondary: const Color(0xFF141007),
      background: const Color(0xFF0A0A0A),
      surface: const Color(0xFF141310),
      surfaceElevated: const Color(0xFF1D1A14),
      surfaceSubtle: const Color(0xFF080706),
      surfaceAlt: const Color(0xFF100E0B),
      field: const Color(0xFF1A1712),
      border: const Color(0x2AD4AF37),
      borderStrong: const Color(0x45D4AF37),
      textPrimary: const Color(0xFFF8F3E7),
      textSecondary: const Color(0xFFD0C7B5),
      textMuted: const Color(0xFF9A907C),
      onDanger: Colors.black,
      backgroundGradient: const [
        Color(0xFF0D0C0A),
        Color(0xFF0A0A0A),
        Color(0xFF070706),
      ],
      cardGradient: const [
        Color(0xFF1C1912),
        Color(0xFF15120D),
        Color(0xFF100E0A),
      ],
      primaryGradient: const [
        Color(0xFFE4C45C),
        Color(0xFFD4AF37),
        Color(0xFF9C7B1F),
      ],
      shadow: Colors.black,
    ),
  );

  static final AppThemeSpec _oceanBlue = AppThemeSpec(
    id: AppThemeId.oceanBlue,
    name: 'Ocean Blue',
    description:
        'Azul-marinho, azul vibrante e superfícies claras com visual tecnológico.',
    preferredBrightness: Brightness.light,
    light: _palette(
      brightness: Brightness.light,
      primary: const Color(0xFF0B63CE),
      onPrimary: Colors.white,
      secondary: const Color(0xFF0A2A4A),
      onSecondary: Colors.white,
      background: const Color(0xFFF2F7FD),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFFFFFFF),
      surfaceSubtle: const Color(0xFFE8F1FA),
      surfaceAlt: const Color(0xFFF7FAFE),
      field: const Color(0xFFFFFFFF),
      border: const Color(0xFFD7E3F0),
      borderStrong: const Color(0xFFB9CDE2),
      textPrimary: const Color(0xFF0A1B2C),
      textSecondary: const Color(0xFF3A5268),
      textMuted: const Color(0xFF566B7F),
      shadow: const Color(0xFF0A2A4A),
    ),
    dark: _palette(
      brightness: Brightness.dark,
      primary: const Color(0xFF4DA3FF),
      onPrimary: const Color(0xFF041423),
      secondary: const Color(0xFF7CC7FF),
      onSecondary: const Color(0xFF041423),
      background: const Color(0xFF06131F),
      surface: const Color(0xFF0B1E2E),
      surfaceElevated: const Color(0xFF10283C),
      surfaceSubtle: const Color(0xFF04101A),
      surfaceAlt: const Color(0xFF081823),
      field: const Color(0xFF0E2334),
      border: const Color(0x2A7CC7FF),
      borderStrong: const Color(0x457CC7FF),
      textPrimary: const Color(0xFFF1F7FF),
      textSecondary: const Color(0xFFC0D2E4),
      textMuted: const Color(0xFF8FA6BA),
      onDanger: Colors.black,
      backgroundGradient: const [
        Color(0xFF091A29),
        Color(0xFF06131F),
        Color(0xFF040D16),
      ],
      cardGradient: const [
        Color(0xFF10283C),
        Color(0xFF0B1E2E),
        Color(0xFF081724),
      ],
      primaryGradient: const [
        Color(0xFF75B8FF),
        Color(0xFF4DA3FF),
        Color(0xFF1B6DBF),
      ],
      shadow: Colors.black,
    ),
  );

  static final AppThemeSpec _forestGreen = AppThemeSpec(
    id: AppThemeId.forestGreen,
    name: 'Forest Green',
    description:
        'Verde-esmeralda e verde-escuro com fundos suaves e equilíbrio natural.',
    preferredBrightness: Brightness.light,
    light: _palette(
      brightness: Brightness.light,
      primary: const Color(0xFF047857),
      onPrimary: Colors.white,
      secondary: const Color(0xFF064E3B),
      onSecondary: Colors.white,
      background: const Color(0xFFF2F8F4),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFFFFFFF),
      surfaceSubtle: const Color(0xFFE7F1EA),
      surfaceAlt: const Color(0xFFF7FBF8),
      field: const Color(0xFFFFFFFF),
      border: const Color(0xFFD2E3D7),
      borderStrong: const Color(0xFFB4CDBE),
      textPrimary: const Color(0xFF0D2117),
      textSecondary: const Color(0xFF34543F),
      textMuted: const Color(0xFF5B7563),
      shadow: const Color(0xFF064E3B),
    ),
    dark: _palette(
      brightness: Brightness.dark,
      primary: const Color(0xFF34D399),
      onPrimary: const Color(0xFF022C1B),
      secondary: const Color(0xFF6EE7B7),
      onSecondary: const Color(0xFF022C1B),
      background: const Color(0xFF06120C),
      surface: const Color(0xFF0B1F15),
      surfaceElevated: const Color(0xFF10291C),
      surfaceSubtle: const Color(0xFF030D08),
      surfaceAlt: const Color(0xFF08170F),
      field: const Color(0xFF0E2418),
      border: const Color(0x2A6EE7B7),
      borderStrong: const Color(0x456EE7B7),
      textPrimary: const Color(0xFFF0FBF4),
      textSecondary: const Color(0xFFC2D9CB),
      textMuted: const Color(0xFF8FAF9B),
      onDanger: Colors.black,
      backgroundGradient: const [
        Color(0xFF0A1A11),
        Color(0xFF06120C),
        Color(0xFF040C08),
      ],
      cardGradient: const [
        Color(0xFF10291C),
        Color(0xFF0B1F15),
        Color(0xFF08180F),
      ],
      primaryGradient: const [
        Color(0xFF66E6B4),
        Color(0xFF34D399),
        Color(0xFF0F8F65),
      ],
      shadow: Colors.black,
    ),
  );

  static final AppThemeSpec _purplePremium = AppThemeSpec(
    id: AppThemeId.purplePremium,
    name: 'Purple Premium',
    description:
        'Roxo profundo, violeta e lavanda em uma composição moderna e sofisticada.',
    preferredBrightness: Brightness.dark,
    light: _palette(
      brightness: Brightness.light,
      primary: const Color(0xFF6D28D9),
      onPrimary: Colors.white,
      secondary: const Color(0xFF4C1D95),
      onSecondary: Colors.white,
      background: const Color(0xFFF8F5FF),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFFFFFFF),
      surfaceSubtle: const Color(0xFFF0EAFB),
      surfaceAlt: const Color(0xFFFBF8FF),
      field: const Color(0xFFFFFFFF),
      border: const Color(0xFFE4DAF3),
      borderStrong: const Color(0xFFCDBDE6),
      textPrimary: const Color(0xFF20122F),
      textSecondary: const Color(0xFF4E3D63),
      textMuted: const Color(0xFF6B5B7E),
      shadow: const Color(0xFF2E1065),
    ),
    dark: _palette(
      brightness: Brightness.dark,
      primary: const Color(0xFFA78BFA),
      onPrimary: const Color(0xFF1B0E33),
      secondary: const Color(0xFFC4B5FD),
      onSecondary: const Color(0xFF1B0E33),
      background: const Color(0xFF0A0614),
      surface: const Color(0xFF140D22),
      surfaceElevated: const Color(0xFF1C1430),
      surfaceSubtle: const Color(0xFF07040F),
      surfaceAlt: const Color(0xFF100A1C),
      field: const Color(0xFF191028),
      border: const Color(0x2AA78BFA),
      borderStrong: const Color(0x45A78BFA),
      textPrimary: const Color(0xFFF7F2FF),
      textSecondary: const Color(0xFFD3C7E8),
      textMuted: const Color(0xFFA79ABF),
      onDanger: Colors.black,
      backgroundGradient: const [
        Color(0xFF0E091A),
        Color(0xFF0A0614),
        Color(0xFF06030D),
      ],
      cardGradient: const [
        Color(0xFF1D1531),
        Color(0xFF160F26),
        Color(0xFF110B1D),
      ],
      primaryGradient: const [
        Color(0xFFBFA9FF),
        Color(0xFFA78BFA),
        Color(0xFF7651D6),
      ],
      shadow: Colors.black,
    ),
  );

  static final AppThemeSpec _cleanLight = AppThemeSpec(
    id: AppThemeId.cleanLight,
    name: 'Clean Light',
    description:
        'Branco predominante, cinza suave e azul discreto em um visual minimalista.',
    preferredBrightness: Brightness.light,
    light: _palette(
      brightness: Brightness.light,
      primary: const Color(0xFF2563EB),
      onPrimary: Colors.white,
      secondary: const Color(0xFF475569),
      onSecondary: Colors.white,
      background: const Color(0xFFF8FAFC),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFFFFFFF),
      surfaceSubtle: const Color(0xFFF1F5F9),
      surfaceAlt: const Color(0xFFFCFDFE),
      field: const Color(0xFFFFFFFF),
      border: const Color(0xFFE2E8F0),
      borderStrong: const Color(0xFFCBD5E1),
      textPrimary: const Color(0xFF0F172A),
      textSecondary: const Color(0xFF475569),
      textMuted: const Color(0xFF5B6B80),
      shadow: const Color(0xFF0F172A),
    ),
    dark: _palette(
      brightness: Brightness.dark,
      primary: const Color(0xFF60A5FA),
      onPrimary: const Color(0xFF0B1220),
      secondary: const Color(0xFF94A3B8),
      onSecondary: const Color(0xFF0B1220),
      background: const Color(0xFF0B1220),
      surface: const Color(0xFF111A2C),
      surfaceElevated: const Color(0xFF17233A),
      surfaceSubtle: const Color(0xFF080E1A),
      surfaceAlt: const Color(0xFF0E1626),
      field: const Color(0xFF142038),
      border: const Color(0x2A94A3B8),
      borderStrong: const Color(0x4594A3B8),
      textPrimary: const Color(0xFFF1F5F9),
      textSecondary: const Color(0xFFC7D2E0),
      textMuted: const Color(0xFF94A3B8),
      onDanger: Colors.black,
      backgroundGradient: const [
        Color(0xFF0E1728),
        Color(0xFF0B1220),
        Color(0xFF080D17),
      ],
      cardGradient: const [
        Color(0xFF17233A),
        Color(0xFF111A2C),
        Color(0xFF0D1523),
      ],
      primaryGradient: const [
        Color(0xFF84BCFC),
        Color(0xFF60A5FA),
        Color(0xFF2F74C8),
      ],
      shadow: Colors.black,
    ),
  );
}

AppPalette _palette({
  required Brightness brightness,
  required Color primary,
  required Color onPrimary,
  required Color secondary,
  Color? onSecondary,
  required Color background,
  required Color surface,
  Color? surfaceElevated,
  Color? surfaceSubtle,
  Color? surfaceAlt,
  Color? field,
  Color? border,
  Color? borderStrong,
  required Color textPrimary,
  required Color textSecondary,
  required Color textMuted,
  Color? success,
  Color? successSoft,
  Color? warning,
  Color? warningSoft,
  Color? danger,
  Color? dangerSoft,
  Color? onDanger,
  Color? info,
  Color? infoSoft,
  List<Color>? backgroundGradient,
  List<Color>? cardGradient,
  List<Color>? primaryGradient,
  Color? shadow,
}) {
  final isDark = brightness == Brightness.dark;
  final successColor =
      success ?? (isDark ? const Color(0xFF34D399) : const Color(0xFF047857));
  final warningColor =
      warning ?? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309));
  final dangerColor =
      danger ?? (isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C));
  final infoColor =
      info ?? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1));
  final backgroundColors =
      backgroundGradient ??
      [
        _mix(background, textPrimary, isDark ? 0.035 : 0.012),
        background,
        _mix(background, Colors.black, isDark ? 0.06 : 0.025),
      ];
  final cardColors =
      cardGradient ??
      [
        _mix(surface, textPrimary, isDark ? 0.055 : 0.0),
        surface,
        _mix(surface, background, isDark ? 0.35 : 0.55),
      ];
  final buttonColors =
      primaryGradient ??
      [
        _mix(primary, Colors.white, 0.10),
        primary,
        _mix(primary, Colors.black, 0.28),
      ];

  return AppPalette(
    brightness: brightness,
    primary: primary,
    onPrimary: onPrimary,
    primaryHover: _mix(primary, isDark ? Colors.white : Colors.white, 0.12),
    primaryActive: _mix(primary, Colors.black, 0.16),
    primarySoft: primary.withValues(alpha: isDark ? 0.20 : 0.13),
    secondary: secondary,
    onSecondary: onSecondary ?? _onColor(secondary),
    background: background,
    surface: surface,
    surfaceElevated:
        surfaceElevated ?? _mix(surface, textPrimary, isDark ? 0.055 : 0.0),
    surfaceSubtle:
        surfaceSubtle ?? _mix(background, textPrimary, isDark ? 0.03 : 0.035),
    surfaceAlt: surfaceAlt ?? _mix(surface, background, 0.55),
    field: field ?? (isDark ? _mix(surface, textPrimary, 0.05) : surface),
    border: border ?? textPrimary.withValues(alpha: isDark ? 0.14 : 0.11),
    borderStrong:
        borderStrong ?? textPrimary.withValues(alpha: isDark ? 0.24 : 0.20),
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textMuted: textMuted,
    success: successColor,
    successSoft:
        successSoft ?? successColor.withValues(alpha: isDark ? 0.18 : 0.12),
    warning: warningColor,
    warningSoft:
        warningSoft ?? warningColor.withValues(alpha: isDark ? 0.18 : 0.12),
    danger: dangerColor,
    dangerSoft:
        dangerSoft ?? dangerColor.withValues(alpha: isDark ? 0.18 : 0.12),
    onDanger: onDanger ?? _onColor(dangerColor),
    info: infoColor,
    infoSoft: infoSoft ?? infoColor.withValues(alpha: isDark ? 0.18 : 0.12),
    backgroundGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: backgroundColors,
    ),
    cardGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: cardColors,
    ),
    primaryGradient: LinearGradient(
      begin: const Alignment(-0.8, -1),
      end: const Alignment(0.8, 1),
      colors: buttonColors,
    ),
    shadow: shadow ?? (isDark ? Colors.black : textPrimary),
  );
}

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;

Color _onColor(Color color) =>
    ThemeData.estimateBrightnessForColor(color) == Brightness.light
    ? Colors.black
    : Colors.white;
