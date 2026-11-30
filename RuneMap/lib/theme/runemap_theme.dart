import 'package:flutter/material.dart';

/// Extension de thème personnalisée pour les couleurs spécifiques aux éléments de RuneMap.
@immutable
class RuneThemeExtension extends ThemeExtension<RuneThemeExtension> {
  final Color runeAccent;
  final Color cardBorder;
  final Color etherColor;
  final Color waterColor;
  final Color fireColor;
  final Color earthColor;

  const RuneThemeExtension({
    required this.runeAccent,
    required this.cardBorder,
    required this.etherColor,
    required this.waterColor,
    required this.fireColor,
    required this.earthColor,
  });

  @override
  RuneThemeExtension copyWith({
    Color? runeAccent,
    Color? cardBorder,
    Color? etherColor,
    Color? waterColor,
    Color? fireColor,
    Color? earthColor,
  }) {
    return RuneThemeExtension(
      runeAccent: runeAccent ?? this.runeAccent,
      cardBorder: cardBorder ?? this.cardBorder,
      etherColor: etherColor ?? this.etherColor,
      waterColor: waterColor ?? this.waterColor,
      fireColor: fireColor ?? this.fireColor,
      earthColor: earthColor ?? this.earthColor,
    );
  }

  @override
  RuneThemeExtension lerp(ThemeExtension<RuneThemeExtension>? other, double t) {
    if (other is! RuneThemeExtension) return this;
    return RuneThemeExtension(
      runeAccent: Color.lerp(runeAccent, other.runeAccent, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      etherColor: Color.lerp(etherColor, other.etherColor, t)!,
      waterColor: Color.lerp(waterColor, other.waterColor, t)!,
      fireColor: Color.lerp(fireColor, other.fireColor, t)!,
      earthColor: Color.lerp(earthColor, other.earthColor, t)!,
    );
  }
}

/// Définition des thèmes clair et sombre de l'application RuneMap.
class RuneMapTheme {
  // Mode Sombre : Obsidienne & Runes Cyan / Or
  static ThemeData get darkTheme {
    const surfaceDark = Color(0xFF0D1117);
    const cardDark = Color(0xFF161B22);
    const cyanRune = Color(0xFF38BDF8);
    const goldRune = Color(0xFFDDF418);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: surfaceDark,
      colorScheme: const ColorScheme.dark(
        primary: cyanRune,
        secondary: goldRune,
        surface: cardDark,
        onSurface: Color(0xFFE6EDF3),
        outline: Color(0xFF30363D),
      ),
      cardTheme: CardThemeData(
        color: cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF30363D), width: 1.2),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceDark,
        foregroundColor: Color(0xFFE6EDF3),
        elevation: 0,
        centerTitle: true,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cyanRune,
          foregroundColor: surfaceDark,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      extensions: const [
        RuneThemeExtension(
          runeAccent: cyanRune,
          cardBorder: Color(0xFF30363D),
          etherColor: Color(0xFFA855F7),
          waterColor: Color(0xFF0EA5E9),
          fireColor: Color(0xFFF97316),
          earthColor: Color(0xFF22C55E),
        ),
      ],
    );
  }

  // Mode Clair : Parchemin Minéral & Gravure Indigo / Bronze
  static ThemeData get lightTheme {
    const surfaceLight = Color(0xFFF4F1EA);
    const cardLight = Color(0xFFFCFBF7);
    const indigoRune = Color(0xFF1E3A8A);
    const bronzeRune = Color(0xFF67B409);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: surfaceLight,
      colorScheme: const ColorScheme.light(
        primary: indigoRune,
        secondary: bronzeRune,
        surface: cardLight,
        onSurface: Color(0xFF1C1917),
        outline: Color(0xFFD6D0C4),
      ),
      cardTheme: CardThemeData(
        color: cardLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFD6D0C4), width: 1.2),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceLight,
        foregroundColor: Color(0xFF1C1917),
        elevation: 0,
        centerTitle: true,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: indigoRune,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      extensions: const [
        RuneThemeExtension(
          runeAccent: bronzeRune,
          cardBorder: Color(0xFFD6D0C4),
          etherColor: Color(0xFF7E22CE),
          waterColor: Color(0xFF0284C7),
          fireColor: Color(0xFFEA580C),
          earthColor: Color(0xFF15803D),
        ),
      ],
    );
  }
}