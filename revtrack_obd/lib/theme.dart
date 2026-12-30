import 'package:material_ui/material_ui.dart';

import 'mesures.dart';

// La couleur des actions reste la même dans les deux modes.
// Les chiffres et les courbes s'éclaircissent sur fond sombre.
const bleuCobalt = Color(0xFF2159D6);
const bleuLumineux = Color(0xFF6195FF);

ThemeData themeRevTrack(Brightness mode, {int accent = 0}) {
  final sombre = mode == Brightness.dark;
  final fond = sombre ? const Color(0xFF0D1015) : const Color(0xFFF5F7F9);
  final surface = sombre ? const Color(0xFF181D24) : Colors.white;
  final fondAction = const [bleuCobalt, Color(0xFF00776E), Color(0xFF7145BB)][accent];
  final teinte = sombre
      ? const [bleuLumineux, Color(0xFF52E5C4), Color(0xFFC4A4FF)][accent]
      : fondAction;
  final palette = ColorScheme.fromSeed(seedColor: fondAction, brightness: mode).copyWith(
    primary: teinte,
    onPrimary: sombre ? fond : Colors.white,
    primaryContainer: fondAction,
    onPrimaryContainer: Colors.white,
    secondaryContainer: fondAction,
    onSecondaryContainer: Colors.white,
    surface: surface,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    onSurface: sombre ? const Color(0xFFF3F6FA) : const Color(0xFF18222A),
    onSurfaceVariant: sombre ? const Color(0xFFA5B1BF) : const Color(0xFF506172),
    outlineVariant: sombre ? const Color(0xFF28303A) : const Color(0xFFE2E8EC),
  );
  return ThemeData(
    colorScheme: palette,
    scaffoldBackgroundColor: fond,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: fondAction,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: fondAction,
    ),
  );
}

// L'identité de l'application reste bleue, indépendamment des seuils d'huile.
Color couleurHuile(ZoneHuile? zone, ColorScheme palette) {
  final sombre = palette.brightness == Brightness.dark;
  switch (zone) {
    case ZoneHuile.froide:
      return sombre ? const Color(0xFF91D7FF) : const Color(0xFF0872AA);
    case ZoneHuile.normale:
      return palette.primary;
    case ZoneHuile.orange:
      return sombre ? const Color(0xFFFFB665) : const Color(0xFFAB5500);
    case ZoneHuile.rouge:
      return sombre ? const Color(0xFFFF7478) : const Color(0xFFC22C34);
    case null:
      return palette.onSurfaceVariant;
  }
}
