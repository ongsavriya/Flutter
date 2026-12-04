import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier<ThemeMode>(
  ThemeMode.system,
);

class HatchiColors {
  // LIGHT MODE COLORS
  static const Color background = Color(0xFFFFF8EE);
  static const Color surfaceCard = Color(0xFFFFFEFA);
  static const Color sageCard = Color(0xFFDDF5E8);
  static const Color sagePill = Color(0xFFBDEBD0);
  static const Color primaryGreen = Color(0xFF168A5B);
  static const Color textDark = Color(0xFF263B32);
  static const Color textMuted = Color(0xFF62766B);
  static const Color goldCoin = Color(0xFFFFD45E);
  static const Color goldDark = Color(0xFF76500A);
  static const Color hpGreen = Color(0xFF20A66B);
  static const Color bondCoral = Color(0xFFF08072);
  static const Color hardRedBg = Color(0xFFFFE6E1);
  static const Color hardRedText = Color(0xFFB54135);
  static const Color borderSubtle = Color(0xFFBFE4CD);
  static const Color warmCircle = Color(0xFFFFE69A);

  // Bright accents for achievement badges and cards.
  static const List<Color> achievementPalette = [
    Color(0xFFFFC857),
    Color(0xFFFF887A),
    Color(0xFF75C9F2),
    Color(0xFFB69AF7),
    Color(0xFFFF9FC5),
    Color(0xFF72D6A0),
  ];

  static Color achievementColor(int index) =>
      achievementPalette[index.abs() % achievementPalette.length];

  // DARK MODE COLORS
  static const Color darkBackground = Color(0xFF172A25);
  static const Color darkSurface = Color(0xFF233B34);
  static const Color darkSurfaceCard = Color(0xFF2B473D);
  static const Color darkSageCard = Color(0xFF355C49);
  static const Color darkSagePill = Color(0xFF47765A);
  static const Color darkPrimaryGreen = Color(0xFF8DE0AE);
  static const Color darkText = Color(0xFFF5F6E9);
  static const Color darkTextMuted = Color(0xFFB8D0C2);
  static const Color darkBorder = Color(0xFF527565);
  static const Color darkGold = Color(0xFFFFD66E);
  static const Color darkGoldText = Color(0xFFFFDF91);
  static const Color darkRedBg = Color(0xFF553633);
  static const Color darkRedText = Color(0xFFFFA99B);

  static Color cardSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkSurfaceCard
        : Colors.white;
  }

  static Color subtleBorder(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkBorder
        : borderSubtle;
  }
}

BoxDecoration hatchiAchievementDecoration(int index) {
  final color = HatchiColors.achievementColor(index);
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [color.withOpacity(0.24), color.withOpacity(0.08)],
    ),
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: color.withOpacity(0.7), width: 1.5),
    boxShadow: [
      BoxShadow(
        color: color.withOpacity(0.14),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

// BACKGROUND DECORATION
BoxDecoration hatchiBackgroundDecoration({
  bool isLoading = false,
  bool isDark = false,
}) {
  if (isDark) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isLoading
            ? const [Color(0xFF294B3A), Color(0xFF203B34), Color(0xFF172A25)]
            : const [Color(0xFF172A25), Color(0xFF203B34), Color(0xFF304B3B)],
        stops: const [0.0, 0.55, 1.0],
      ),
    );
  }

  if (isLoading) {
    return const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFDDF8E9), Color(0xFFFFF0C9), Color(0xFFFFDCCB)],
        stops: [0.0, 0.5, 1.0],
      ),
    );
  }

  return const BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFF8EE), Color(0xFFFFF0DE), Color(0xFFFFE3D3)],
      stops: [0.0, 0.55, 1.0],
    ),
  );
}

// HATCHIQUEST THEMES
class HatchiTheme {
  // LIGHT THEME
  static ThemeData get lightTheme {
    final baseText = GoogleFonts.nunitoTextTheme();

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: HatchiColors.background,

      colorScheme: ColorScheme.fromSeed(
        seedColor: HatchiColors.primaryGreen,
        brightness: Brightness.light,
        surface: HatchiColors.background,
      ),

      cardTheme: CardThemeData(
        color: HatchiColors.surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: HatchiColors.borderSubtle, width: 1),
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return HatchiColors.primaryGreen;
          }
          return HatchiColors.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return HatchiColors.sagePill;
          }
          return HatchiColors.surfaceCard;
        }),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: HatchiColors.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: HatchiColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: HatchiColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: HatchiColors.primaryGreen,
            width: 1.5,
          ),
        ),
      ),

      textTheme: baseText.copyWith(
        headlineMedium: GoogleFonts.nunito(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: HatchiColors.textDark,
          letterSpacing: -0.4,
        ),
        titleLarge: GoogleFonts.nunito(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: HatchiColors.textDark,
        ),
        titleMedium: GoogleFonts.nunito(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: HatchiColors.textDark,
        ),
        bodyMedium: GoogleFonts.nunito(
          fontSize: 14,
          color: HatchiColors.textDark,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: HatchiColors.primaryGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.nunito(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: HatchiColors.primaryGreen,
          side: const BorderSide(color: HatchiColors.borderSubtle, width: 1.5),
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.nunito(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // DARK THEME
  static ThemeData get darkTheme {
    final baseText = GoogleFonts.nunitoTextTheme(ThemeData.dark().textTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,

      scaffoldBackgroundColor: HatchiColors.darkBackground,

      colorScheme: const ColorScheme.dark(
        primary: HatchiColors.darkPrimaryGreen,
        secondary: HatchiColors.darkGold,
        surface: HatchiColors.darkSurface,
        error: HatchiColors.darkRedText,
        onPrimary: HatchiColors.darkBackground,
        onSecondary: HatchiColors.darkBackground,
        onSurface: HatchiColors.darkText,
        onError: Colors.white,
      ),

      textTheme: baseText.copyWith(
        headlineMedium: GoogleFonts.nunito(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: HatchiColors.darkText,
          letterSpacing: -0.4,
        ),
        titleLarge: GoogleFonts.nunito(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: HatchiColors.darkText,
        ),
        titleMedium: GoogleFonts.nunito(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: HatchiColors.darkText,
        ),
        bodyMedium: GoogleFonts.nunito(
          fontSize: 14,
          color: HatchiColors.darkText,
        ),
        bodySmall: GoogleFonts.nunito(
          fontSize: 12,
          color: HatchiColors.darkTextMuted,
        ),
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: HatchiColors.darkBackground,
        foregroundColor: HatchiColors.darkText,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),

      cardTheme: CardThemeData(
        color: HatchiColors.darkSurfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: HatchiColors.darkBorder, width: 1),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: HatchiColors.darkPrimaryGreen,
          foregroundColor: HatchiColors.darkBackground,
          elevation: 0,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.nunito(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: HatchiColors.darkSurface,
          foregroundColor: HatchiColors.darkPrimaryGreen,
          side: const BorderSide(color: HatchiColors.darkBorder, width: 1.5),
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.nunito(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      dividerColor: HatchiColors.darkBorder,

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return HatchiColors.darkPrimaryGreen;
          }
          return HatchiColors.darkTextMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return HatchiColors.darkSagePill;
          }
          return HatchiColors.darkSurface;
        }),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: HatchiColors.darkSurface,
        hintStyle: const TextStyle(color: HatchiColors.darkTextMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: HatchiColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: HatchiColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: HatchiColors.darkPrimaryGreen,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

extension HatchiThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  ColorScheme get hColors => Theme.of(this).colorScheme;

  ColorScheme get colors => hColors;
}
