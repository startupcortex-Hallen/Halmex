import 'package:flutter/material.dart';

class AppTokens {
  const AppTokens._();

  static const radiusXs = 4.0;
  static const radiusSm = 8.0;
  static const radiusMd = 12.0;
  static const radiusLg = 16.0;
  static const radiusXl = 20.0;

  static const space1 = 4.0;
  static const space2 = 8.0;
  static const space3 = 12.0;
  static const space4 = 16.0;
  static const space5 = 20.0;
  static const space6 = 24.0;
  static const space8 = 32.0;
  static const space10 = 40.0;

  static const touchMin = 44.0;
  static const touchButton = 48.0;
  static const sidebarWidth = 260.0;
  static const sidebarRailWidth = 84.0;
  static const pagePaddingMobile = 20.0;
  static const pagePaddingDesktop = 24.0;
  static const contentMaxWidth = 1440.0;

  static const mobileBreakpoint = 600.0;
  static const tabletBreakpoint = 1024.0;

  static const durationFast = Duration(milliseconds: 160);
  static const durationBase = Duration(milliseconds: 220);
  static const durationSlow = Duration(milliseconds: 320);

  static const curveStandard = Curves.easeOutCubic;

  static EdgeInsets pagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return EdgeInsets.symmetric(
      horizontal: width >= tabletBreakpoint ? pagePaddingDesktop : pagePaddingMobile,
      vertical: space5,
    );
  }
}
