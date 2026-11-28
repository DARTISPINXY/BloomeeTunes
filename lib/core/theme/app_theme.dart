import 'package:flutter/material.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  THEME CENTRALE  (stile Spotify)
///
///  Questo è l'UNICO file da toccare per cambiare l'aspetto dell'app:
///   • colori           → sezione "PALETTE"
///   • raggi / misure   → sezione "FORMA E MISURE"
///   • font             → sezione "FONT"
///   • componenti Material (barra di navigazione, bottoni, dialog, ...)
///                      → `defaultThemeData` in fondo al file
///
///  I vecchi nomi (themeColor, primaryColor1, accentColor2, ...) restano come
///  alias in fondo, così le ~78 schermate che li usano seguono il tema senza
///  essere modificate.
/// ─────────────────────────────────────────────────────────────────────────
class AppTheme {
  // ── PALETTE ─────────────────────────────────────────────────────────────
  /// Sfondo principale delle schermate.
  static const background = Color(0xFF121212);

  /// Card, barre, pannelli leggermente sollevati.
  static const surface = Color(0xFF181818);

  /// Elementi sollevati: dialog, menu, campo di ricerca, mini player.
  static const surfaceElevated = Color(0xFF282828);

  /// Stato premuto / hover.
  static const surfaceHighlight = Color(0xFF333333);

  /// Colore d'accento (verde). Cambialo qui per ricolorare tutta l'app.
  static const accent = Color(0xFF1DB954);

  /// Variante più chiara dell'accento (hover, tracce attive).
  static const accentBright = Color(0xFF1ED760);

  /// Testo/icone sopra l'accento (nei bottoni verdi).
  static const onAccent = Color(0xFF000000);

  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFB3B3B3);
  static const textDisabled = Color(0xFF6A6A6A);

  static const divider = Color(0x1FFFFFFF);
  static const error = Color(0xFFE91429);

  // ── FORMA E MISURE ──────────────────────────────────────────────────────
  static const radiusSmall = 4.0; // copertine nelle liste
  static const radiusMedium = 8.0; // card, mini player, campi
  static const radiusLarge = 16.0; // bottom sheet, dialog
  static const radiusPill = 500.0; // bottoni e chip

  static const miniPlayerHeight = 64.0;
  static const miniPlayerArtworkSize = 48.0;
  static const navBarHeight = 64.0;

  // ── FONT ────────────────────────────────────────────────────────────────
  /// Spotify usa "Circular", che non è libero: Gilroy (già incluso) è il
  /// più vicino. Per cambiarlo, modifica solo [fontFamily].
  static const fontFamily = 'Gilroy';

  static const primaryTextStyle = TextStyle(fontFamily: "Fjalla");
  static const secondoryTextStyle = TextStyle(fontFamily: fontFamily);
  static const secondoryTextStyleMedium =
      TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700);
  static const tertiaryTextStyle = TextStyle(fontFamily: "CodePro");
  static const fontAwesomeRegularFont =
      TextStyle(fontFamily: "FontAwesome-Regular");
  static const fontAwesomeSolidFont =
      TextStyle(fontFamily: "FontAwesome-Solids");

  /// Titolo di sezione (es. "Ascoltati di recente").
  static const sectionTitleStyle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: textPrimary,
    letterSpacing: -0.2,
  );

  // ── ALIAS COMPATIBILI (non rimuovere: sono usati in tutta l'app) ────────
  static const themeColor = background;
  static const primaryColor1 = textPrimary;
  static const primaryColor2 = textSecondary;
  static const accentColor1 = accentBright;
  static const accentColor1light = accentBright;
  static const accentColor2 = accent;
  static const successColor = accent;

  // ── THEME DATA ──────────────────────────────────────────────────────────
  ThemeData get defaultThemeData {
    const scheme = ColorScheme.dark(
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      surface: background,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      surfaceContainerHighest: surfaceElevated,
      outline: divider,
      error: error,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      primaryColorDark: accent,
      splashFactory: InkRipple.splashFactory,
      highlightColor: surfaceHighlight.withValues(alpha: 0.4),
      iconTheme: const IconThemeData(color: textPrimary),
      dividerTheme: const DividerThemeData(color: divider, thickness: 0.5),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(textDisabled),
        interactive: true,
        radius: const Radius.circular(10),
        thickness: WidgetStateProperty.all(5),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
      ),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: accent),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.35),
        selectionHandleColor: accent,
      ),

      // Barra di navigazione in basso: piatta, icone + etichetta, niente pillola.
      navigationBarTheme: NavigationBarThemeData(
        height: navBarHeight,
        backgroundColor: background.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 26,
              color: states.contains(WidgetState.selected)
                  ? textPrimary
                  : textSecondary,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: states.contains(WidgetState.selected)
                  ? textPrimary
                  : textSecondary,
            )),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: background,
        indicatorColor: Colors.transparent,
        selectedIconTheme: IconThemeData(color: textPrimary),
        unselectedIconTheme: IconThemeData(color: textSecondary),
        selectedLabelTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            color: textPrimary),
        unselectedLabelTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            color: textSecondary),
      ),

      // Bottoni: pillola verde con testo nero (primario), pillola bordata (secondario).
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontWeight: FontWeight.w800,
              fontSize: 15),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(
              fontFamily: fontFamily, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: textDisabled),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(
              fontFamily: fontFamily, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: textPrimary,
          textStyle: const TextStyle(
              fontFamily: fontFamily, fontWeight: FontWeight.w700),
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? onAccent : textSecondary),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? accent : surfaceHighlight),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: textPrimary,
        inactiveTrackColor: surfaceHighlight,
        thumbColor: textPrimary,
        trackHeight: 4,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceElevated,
        selectedColor: accent,
        disabledColor: surface,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            color: textPrimary),
        secondaryLabelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            color: onAccent),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: textSecondary,
        textColor: textPrimary,
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceElevated,
        hintStyle: const TextStyle(color: textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: textPrimary, width: 1.5),
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: const WidgetStatePropertyAll(surfaceElevated),
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium))),
      ),

      // Superfici sollevate
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusLarge)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
              top: Radius.circular(radiusLarge)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceElevated,
        contentTextStyle:
            const TextStyle(fontFamily: fontFamily, color: textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium)),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: textPrimary),
      ),
      dropdownMenuTheme: const DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surfaceElevated),
        ),
        textStyle: TextStyle(color: textPrimary),
      ),
      menuTheme: const MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surfaceElevated),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium)),
      ),
    );
  }
}

/// Backward-compat alias for [AppTheme].
/// Prefer importing from [core/theme/app_theme.dart] and using [AppTheme] directly.
// ignore: camel_case_types
typedef Default_Theme = AppTheme;
