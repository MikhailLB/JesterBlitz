import 'package:flutter/material.dart';

/// Central palette sampled from the game's art assets (gold + purple).
class JBColors {
  static const Color bgDeep = Color(0xFF1F0F2E);
  static const Color purpleDark = Color(0xFF341840);
  static const Color purple = Color(0xFF4A2A63);
  static const Color purpleLight = Color(0xFF6E3F8F);
  static const Color wine = Color(0xFF8E2658);
  static const Color gold = Color(0xFFE9B824);
  static const Color goldLight = Color(0xFFF6D365);
  static const Color parchment = Color(0xFFF3E6C4);
  static const Color ink = Color(0xFF1A1020);
}

// Fonts are bundled in assets/fonts/ and declared in pubspec.yaml so the
// game works fully offline without any network requests.
class JBText {
  static TextStyle title(double size, {Color color = JBColors.gold}) =>
      TextStyle(
        fontFamily: 'CinzelDecorative',
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 1.0,
      );

  static TextStyle heading(double size, {Color color = JBColors.goldLight}) =>
      TextStyle(
        fontFamily: 'Cinzel',
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 0.5,
      );

  static TextStyle body(double size, {Color color = Colors.white}) =>
      TextStyle(
        fontFamily: 'Spectral',
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color,
      );
}

ThemeData buildJesterTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: JBColors.bgDeep,
    colorScheme: ColorScheme.fromSeed(
      seedColor: JBColors.purple,
      brightness: Brightness.dark,
      primary: JBColors.gold,
      secondary: JBColors.wine,
      surface: JBColors.purpleDark,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme
        .apply(fontFamily: 'Spectral')
        .apply(
          bodyColor: Colors.white,
          displayColor: JBColors.gold,
        ),
  );
}

/// Reusable assets path map so the rest of the app never hard-codes strings.
class JBAssets {
  static const String dir = 'assets/';
  static const String logo = '${dir}logo.webp';
  static const String icon = '${dir}icon2.png';
  static const String background = '${dir}bg.webp';
  static const String cardBack = '${dir}card_back.webp';
  static const String loadingVertical = '${dir}Vertical_LoadingScreen.webp';
  static const String loadingHorizontal = '${dir}Horizontal_LoadingScreen.webp';

  // Gray-flow custom screens — orientation-aware backgrounds.
  static const String nowifiVertical = '${dir}Vertical_Nowifi_Screen.webp';
  static const String nowifiHorizontal = '${dir}Horizontal_Nowifi_Screen.webp';
  static const String pushPromoVertical =
      '${dir}Vertical_Notifications_Screen.webp';
  static const String pushPromoHorizontal =
      '${dir}Horizontal_Notifications_Screen.webp';

  /// All face illustrations available for the memory deck.
  static const List<String> faces = [
    '${dir}jester_face.webp',
    '${dir}crown.webp',
    '${dir}bell.webp',
    '${dir}fools_cap.webp',
    '${dir}mask.webp',
    '${dir}scepter.webp',
    '${dir}goblet.webp',
    '${dir}rabbit.webp',
    '${dir}flag.webp',
    '${dir}joker_ace.webp',
    '${dir}wild_joker.webp',
  ];
}
