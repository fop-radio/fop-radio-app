import 'package:flutter/material.dart';

import '../models/cms.dart';
import 'util.dart';

const _fallbackPrimary = Color(0xFFD7263D);
const _fallbackAccent = Color(0xFF1B998B);

/// Dark broadcast theme tinted with the CMS colours.
ThemeData buildTheme(AppConfig? cfg) {
  final primary = parseHexColor(cfg?.primaryColorHex) ?? _fallbackPrimary;
  final accent = parseHexColor(cfg?.accentColorHex) ?? _fallbackAccent;
  final scheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.dark,
    primary: primary,
    secondary: accent,
    surface: const Color(0xFF121216),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFF0B0B0E),
    appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF0B0B0E), elevation: 0, centerTitle: false),
    cardTheme: CardThemeData(
      color: const Color(0xFF17171C),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    chipTheme: ChipThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF101014),
      indicatorColor: primary.withValues(alpha: 0.25),
      height: 64,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF17171C),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    ),
  );
}
