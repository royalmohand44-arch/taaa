import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Saved preference enum preserved for backwards compatibility with existing
/// user settings. All values resolve to the official TAA'A Royal Burgundy &
/// Rose Gold visual identity.
enum AppPalette { emerald, royal, amber, plum }

/// Official TAA'A Brand Color System.
///
/// Primary palette (exact hex values):
/// - Dusty Rose (وردي مغبر):       `#EADCD9`
/// - Royal Burgundy (عنّابي ملكي): `#6E1B2E`
/// - Dark Wine (نبيذ داكن):        `#2E0D16`
/// - Rose Gold (ذهب وردي):         `#C08552`
///
/// Surface hierarchy tones below are strictly tonal blends of those 4 official
/// colors — zero foreign hue families.
class TaaaBrand {
  const TaaaBrand._();

  // Official 4 core brand colors (deepened subtly for richer calm contrast)
  static const Color dustyRose = Color(0xFFE0CFCB);
  static const Color royalBurgundy = Color(0xFF541322);
  static const Color darkWine = Color(0xFF1F080E);
  static const Color roseGold = Color(0xFFB07645);

  // Tonal highlights & surface blends strictly derived from the 4 core colors
  /// Dark mode mid-stop between Dark Wine and Royal Burgundy.
  static const Color burgundyMid = Color(0xFF340D18);

  /// Dark mode card surface (Dark Wine blended ~24% toward Royal Burgundy).
  static const Color darkCard = Color(0xFF2A0B14);

  /// Dark mode elevated surface / active sheet (Dark Wine blended ~56% toward Royal Burgundy).
  static const Color darkCardElevated = Color(0xFF3B101C);

  /// Dark mode deepest edge for calm atmospheric contrast & shadows.
  static const Color darkAbyss = Color(0xFF140509);

  /// Dark mode secondary muted ink (Dusty Rose softened toward Rose Gold/Wine, >8:1 on card).
  static const Color darkMuted = Color(0xFFC2ACA6);

  /// Dark mode hairline border (Rose Gold @ 24% alpha).
  static const Color darkLine = Color(0x3DB07645);

  /// Light mode top gradient highlight (slightly deepened Dusty Rose).
  static const Color lightBgTop = Color(0xFFEBDAD6);

  /// Light mode bottom gradient edge (warm deepened Dusty Rose).
  static const Color lightBgBottom = Color(0xFFCFB3AD);

  /// Light mode card surface (gentle lifted Dusty Rose ivory).
  static const Color lightCard = Color(0xFFEFE3E0);

  /// Light mode secondary surface (soft Dusty Rose step).
  static const Color lightSoft = Color(0xFFD2B9B3);

  /// Light mode secondary ink (Dark Wine softened toward Dusty Rose, >6.5:1 on Dusty Rose).
  static const Color lightMuted = Color(0xFF543039);

  /// Light mode hairline border (muted rose-gold tint).
  static const Color lightLine = Color(0xFFC5ACA5);

  /// Deepened Rose Gold for sharp legibility on light Dusty Rose surfaces.
  static const Color roseGoldDeep = Color(0xFF80502A);

  /// Soft illuminated Rose Gold highlight for subtle button gradients on dark.
  static const Color roseGoldLight = Color(0xFFC99062);

  // Semantic error colors (used exclusively for destructive states/errors)
  static const Color errorLight = Color(0xFF9A1F2F);
  static const Color errorDark = Color(0xFFE89BA2);
}

/// Centralized font family registry for TAA'A.
///
/// Calligraphy / manuscript fonts (`UthmanicHafs`, `Elgharib*`) are strictly
/// untouched and remain dedicated to the Quran Mushaf, Basmala, Surah headers,
/// and 5-prayer calligraphy.
abstract final class AppFonts {
  /// Clean everyday UI text, subtitles, settings, chips, buttons & nav labels.
  static const String body = 'ThickNaskhSwash';

  /// Primary iconic display font (`29LT Azahar Display AL TN Trial Black`).
  /// Always paired with fallback fonts for any missing glyphs/digits.
  static const String display = 'AzaharDisplay';

  /// Thick geometric modern Arabic display font (5 weights: 400–900; Arabic
  /// glyphs + Arabic-Indic digits; paired with `Thick Naskh Swash` fallback).
  static const String bunyaad = 'Bunyaad';

  /// Heritage Saudi Arabic display font (LGPL, full Arabic + Latin + digits).
  static const String tasees = 'Tasees';

  /// Editorial Arabic serif for reflective reading (Hadith, Adhkar body).
  static const String thmanyah = 'ThmanyahSerif';

  /// Preserved manuscript font for the Holy Quran.
  static const String quran = 'UthmanicHafs';
}

/// Typography hierarchy centered on **Azahar Display** as the primary brand
/// & headline font, supported harmoniously by **Bunyaad**, **Tasees**,
/// **Thmanyah Serif Text Bold**, and **Thick Naskh Swash**:
/// - **AzaharDisplay**: Primary brand title, splash title & screen/AppBar titles.
/// - **Bunyaad (Bold/ExtraBold/Black)**: Thick modern card headlines.
/// - **Tasees**: Sacred/heritage titles, section headers & splash tagline.
/// - **ThmanyahSerif**: Long reflective reading passages (Hadith, Adhkar).
/// - **Thick Naskh Swash**: Everyday UI copy, settings, metadata, chips, buttons & controls.
abstract final class AppTextStyles {
  /// Splash app brand title (`طاعة`) — Primary Azahar Display.
  static TextStyle splashBrand(Color color) => TextStyle(
        fontFamily: AppFonts.display,
        fontFamilyFallback: const [AppFonts.bunyaad, AppFonts.body],
        fontSize: 44,
        fontWeight: FontWeight.w900,
        height: 1.24,
        color: color,
      );

  /// Splash subtitle tagline (`الصلاة • القرآن • الأذكار`).
  static TextStyle splashTagline(Color color) => TextStyle(
        fontFamily: AppFonts.tasees,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: color,
      );

  /// Primary brand / main shell headers (`طاعة`, `المزيد`) — Azahar Display.
  static TextStyle brandTitle(Color color, {double size = 24}) => TextStyle(
        fontFamily: AppFonts.display,
        fontFamilyFallback: const [AppFonts.bunyaad, AppFonts.body],
        fontSize: size,
        fontWeight: FontWeight.w900,
        height: 1.28,
        color: color,
      );

  /// Primary screen & AppBar titles (Prayer, Quran, Adhkar, etc.) — Azahar Display.
  static TextStyle screenTitle(Color color, {double size = 21}) => TextStyle(
        fontFamily: AppFonts.display,
        fontFamilyFallback: const [AppFonts.bunyaad, AppFonts.body],
        fontSize: size,
        fontWeight: FontWeight.w900,
        height: 1.30,
        color: color,
      );

  /// Heritage Arabic section headings across screens.
  static TextStyle sectionHeading(Color color, {double size = 16.5}) =>
      TextStyle(
        fontFamily: AppFonts.tasees,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.36,
        color: color,
      );

  /// Thick geometric card titles (primary Adhkar photo cards, hero action cards).
  static TextStyle cardTitle(
    Color color, {
    double size = 16,
    List<Shadow>? shadows,
  }) =>
      TextStyle(
        fontFamily: AppFonts.bunyaad,
        fontFamilyFallback: const [AppFonts.body],
        fontSize: size,
        fontWeight: FontWeight.w800,
        height: 1.32,
        color: color,
        shadows: shadows,
      );

  /// Sacred / heritage highlight titles (99 Names of Allah, featured milestones).
  static TextStyle heritageTitle(
    Color color, {
    double size = 20,
    List<Shadow>? shadows,
  }) =>
      TextStyle(
        fontFamily: AppFonts.tasees,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.38,
        color: color,
        shadows: shadows,
      );

  /// Soulful editorial serif for long Hadith & Adhkar reading passages.
  static TextStyle editorialReading(
    Color color, {
    double size = 15.8,
    double height = 1.92,
  }) =>
      TextStyle(
        fontFamily: AppFonts.thmanyah,
        fontFamilyFallback: const [AppFonts.body],
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: height,
        color: color,
      );
}

/// Unified corner radius scale across TAA'A.
class AppRadii {
  const AppRadii._();

  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double pill = 999;
}

class AppColors {
  final Color bg;
  final Color card;
  final Color text;
  final Color muted;
  final Color line;
  final Color main;
  final Color soft;
  final Color gold;
  final bool isDark;

  const AppColors({
    required this.bg,
    required this.card,
    required this.text,
    required this.muted,
    required this.line,
    required this.main,
    required this.soft,
    required this.gold,
    required this.isDark,
  });

  /// Exact Royal Burgundy (`#6E1B2E`).
  Color get burgundy => TaaaBrand.royalBurgundy;

  /// Exact Dark Wine (`#2E0D16`).
  Color get darkWine => TaaaBrand.darkWine;

  /// Exact Dusty Rose (`#EADCD9`).
  Color get dustyRose => TaaaBrand.dustyRose;

  /// Exact Rose Gold (`#C08552`).
  Color get roseGold => TaaaBrand.roseGold;

  /// High-contrast foreground on Royal Burgundy / Dark Wine surfaces.
  Color get onBurgundy => TaaaBrand.dustyRose;

  /// Semantic card-level surface elevation step.
  Color get cardElevated =>
      isDark ? TaaaBrand.darkCardElevated : TaaaBrand.lightSoft;

  /// Semantic error color reserved solely for destructive actions & errors.
  Color get error => isDark ? TaaaBrand.errorDark : TaaaBrand.errorLight;

  static const AppColors _light = AppColors(
    bg: TaaaBrand.dustyRose,
    card: TaaaBrand.lightCard,
    text: TaaaBrand.darkWine,
    muted: TaaaBrand.lightMuted,
    line: TaaaBrand.lightLine,
    main: TaaaBrand.royalBurgundy,
    soft: TaaaBrand.lightSoft,
    gold: TaaaBrand.roseGoldDeep,
    isDark: false,
  );

  static const AppColors _dark = AppColors(
    bg: TaaaBrand.darkWine,
    card: TaaaBrand.darkCard,
    text: TaaaBrand.dustyRose,
    muted: TaaaBrand.darkMuted,
    line: TaaaBrand.darkLine,
    main: TaaaBrand.dustyRose,
    soft: TaaaBrand.royalBurgundy,
    gold: TaaaBrand.roseGold,
    isDark: true,
  );

  static AppColors of(AppPalette palette, bool dark) {
    return dark ? _dark : _light;
  }
}

class AppGradients {
  /// **Burgundy Night** — Unified royal diagonal background for Dark Mode
  /// (`topRight → bottomLeft`: `#2E0D16 → #4B1422 → #6E1B2E`).
  static const LinearGradient burgundyNight = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    stops: [0.0, 0.52, 1.0],
    colors: [
      TaaaBrand.darkWine,
      TaaaBrand.burgundyMid,
      TaaaBrand.royalBurgundy,
    ],
  );

  /// **Dusty Rose Day** — Soft warm diagonal background for Light Mode
  /// (`topRight → bottomLeft`: `#F5ECEA → #EADCD9 → #DEC8C3`).
  static const LinearGradient dustyDay = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    stops: [0.0, 0.54, 1.0],
    colors: [
      TaaaBrand.lightBgTop,
      TaaaBrand.dustyRose,
      TaaaBrand.lightBgBottom,
    ],
  );

  /// Primary screen background gradient derived strictly from the official
  /// Royal Burgundy / Dark Wine / Dusty Rose / Rose Gold palette.
  static LinearGradient scaffold(AppColors c) =>
      c.isDark ? burgundyNight : dustyDay;

  static LinearGradient card(AppColors c) => LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: c.isDark
            ? const [
                TaaaBrand.darkCardElevated,
                TaaaBrand.darkCard,
              ]
            : const [
                Color(0xFFF5ECEA),
                TaaaBrand.lightCard,
              ],
      );

  /// Rich Royal Burgundy → Dark Wine hero gradient.
  static LinearGradient burgundyHero() => const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        stops: [0.0, 0.52, 1.0],
        colors: [
          TaaaBrand.royalBurgundy,
          TaaaBrand.burgundyMid,
          TaaaBrand.darkWine,
        ],
      );

  /// Warm Rose Gold primary action gradient.
  static LinearGradient roseGoldAction() => const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          TaaaBrand.roseGoldLight,
          TaaaBrand.roseGold,
        ],
      );

  /// Deep Royal Burgundy action gradient (used for active controls & switches).
  static LinearGradient burgundyAction() => const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          Color(0xFF6B1A2D),
          TaaaBrand.royalBurgundy,
        ],
      );
}

class AppTheme {
  static ThemeData build(AppPalette palette, bool dark) {
    final c = AppColors.of(palette, dark);
    final errorColor = c.error;
    final scheme = ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: TaaaBrand.royalBurgundy,
      onPrimary: TaaaBrand.dustyRose,
      secondary: TaaaBrand.roseGold,
      onSecondary: TaaaBrand.darkWine,
      error: errorColor,
      onError: dark ? TaaaBrand.darkWine : TaaaBrand.dustyRose,
      surface: c.card,
      onSurface: c.text,
      surfaceContainerHighest: c.cardElevated,
      outline: c.line,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? TaaaBrand.darkWine : c.bg,
      fontFamily: AppFonts.body,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: c.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              dark ? Brightness.light : Brightness.dark,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarContrastEnforced: false,
        ),
        titleTextStyle: AppTextStyles.screenTitle(c.text, size: 20),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _SmoothPageTransitionsBuilder(),
          TargetPlatform.iOS: _SmoothPageTransitionsBuilder(),
        },
      ),
      cardTheme: CardThemeData(
        color: c.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: c.line),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
          side: BorderSide(color: c.line),
        ),
        titleTextStyle: AppTextStyles.screenTitle(c.text, size: 18),
        contentTextStyle: TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 14,
          color: c.muted,
          height: 1.55,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl),
          ),
          side: BorderSide(color: c.line),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: dark ? TaaaBrand.royalBurgundy : TaaaBrand.darkWine,
        contentTextStyle: const TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: TaaaBrand.dustyRose,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: c.line),
        ),
        textStyle: TextStyle(
          fontFamily: AppFonts.body,
          color: c.text,
          fontSize: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.card,
        selectedColor: TaaaBrand.royalBurgundy,
        disabledColor: c.soft,
        secondarySelectedColor: TaaaBrand.royalBurgundy,
        labelStyle: TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: c.text,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: TaaaBrand.dustyRose,
        ),
        side: BorderSide(color: c.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TaaaBrand.dustyRose;
          }
          return dark ? TaaaBrand.darkMuted : TaaaBrand.royalBurgundy;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return dark ? TaaaBrand.roseGold : TaaaBrand.royalBurgundy;
          }
          return c.cardElevated;
        }),
        trackOutlineColor: WidgetStateProperty.all(c.line),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TaaaBrand.royalBurgundy;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(TaaaBrand.dustyRose),
        side: BorderSide(color: c.muted, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: dark ? TaaaBrand.roseGold : TaaaBrand.royalBurgundy,
        linearTrackColor: c.line,
        circularTrackColor: c.line,
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      dividerColor: c.line,
      iconTheme: IconThemeData(color: c.text),
      listTileTheme: ListTileThemeData(
        iconColor: c.gold,
        textColor: c.text,
        subtitleTextStyle: TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 12.5,
          color: c.muted,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: TaaaBrand.royalBurgundy,
          foregroundColor: TaaaBrand.dustyRose,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: TaaaBrand.royalBurgundy,
          foregroundColor: TaaaBrand.dustyRose,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: dark ? TaaaBrand.roseGold : TaaaBrand.royalBurgundy,
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          side: BorderSide(color: c.line),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: dark ? TaaaBrand.roseGold : TaaaBrand.royalBurgundy,
        foregroundColor: dark ? TaaaBrand.darkWine : TaaaBrand.dustyRose,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.card,
        hintStyle: TextStyle(color: c.muted, fontFamily: AppFonts.body),
        labelStyle: TextStyle(color: c.muted, fontFamily: AppFonts.body),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: c.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: dark ? TaaaBrand.roseGold : TaaaBrand.royalBurgundy,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

class _SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const _SmoothPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutQuart,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(-0.018, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get appColors {
    final dark = Theme.of(this).brightness == Brightness.dark;
    return dark ? AppColors._dark : AppColors._light;
  }
}
