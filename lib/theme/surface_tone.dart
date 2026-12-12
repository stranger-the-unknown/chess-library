import 'package:flutter/material.dart';

/// These are full surface palettes. Launcher icons and accent colours
/// remain independently selectable via AppLook.
enum SurfaceTone {
  system(ThemeMode.system, 'settings.themeSystem'),
  light(ThemeMode.light, 'settings.themeLight'),
  linen(ThemeMode.light, 'tone.linen', Color(0xFFEFE0C6)),
  sage(ThemeMode.light, 'tone.sage', Color(0xFFCFDED0)),
  mist(ThemeMode.light, 'tone.mist', Color(0xFFC9D7E5)),
  lilac(ThemeMode.light, 'tone.lilac', Color(0xFFD5CADD)),
  slate(ThemeMode.dark, 'tone.slate', Color(0xFF3B485D)),
  dusk(ThemeMode.dark, 'tone.dusk', Color(0xFF44394F)),
  coffee(ThemeMode.dark, 'tone.coffee', Color(0xFF3C2E2A)),
  pine(ThemeMode.dark, 'tone.pine', Color(0xFF193932)),
  dark(ThemeMode.dark, 'settings.themeDark');

  const SurfaceTone(this.mode, this.label, [this.background]);
  final ThemeMode mode;
  final String label;
  final Color? background;

  static SurfaceTone fromStored(String? id, ThemeMode legacy) =>
      values.firstWhere((tone) => tone.name == id,
          orElse: () => values.byName(legacy.name));
}
