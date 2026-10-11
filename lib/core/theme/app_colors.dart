import 'package:flutter/material.dart';

/// Central brand colors, sampled by eye from the Fitness Land logo.
/// Replace the hex values here if the official brand guide differs.
abstract final class AppColors {
  // Logo colors
  static const Color brandBlue = Color(0xFF5B94D3); // barbell plates
  static const Color charcoal = Color(0xFF2E2F33); // figure and wordmark

  // Energetic accent used sparingly for highlights (not in the logo).
  static const Color accent = Color(0xFFE8650A);

  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2F6DB5), // darker brand blue for readable contrast
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFD6E6F8),
    onPrimaryContainer: Color(0xFF0E2C4D),
    secondary: Color(0xFF4A4D55),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFE3E4E8),
    onSecondaryContainer: Color(0xFF1B1C1F),
    tertiary: accent,
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFFFDCC7),
    onTertiaryContainer: Color(0xFF3B1700),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFF7F8FA),
    onSurface: charcoal,
    onSurfaceVariant: Color(0xFF5C6068),
    outline: Color(0xFF8A9099),
    outlineVariant: Color(0xFFD0D5DC),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFF1F3F6),
    surfaceContainer: Color(0xFFECEFF3),
    surfaceContainerHigh: Color(0xFFE6E9EE),
    surfaceContainerHighest: Color(0xFFE0E4EA),
  );

  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF8DB8EA),
    onPrimary: Color(0xFF0B2A4A),
    primaryContainer: Color(0xFF1F4F85),
    onPrimaryContainer: Color(0xFFD6E6F8),
    secondary: Color(0xFFB9BCC4),
    onSecondary: Color(0xFF2A2B2F),
    secondaryContainer: Color(0xFF40434A),
    onSecondaryContainer: Color(0xFFE3E4E8),
    tertiary: Color(0xFFFFB68A),
    onTertiary: Color(0xFF4F2300),
    tertiaryContainer: Color(0xFF7A3500),
    onTertiaryContainer: Color(0xFFFFDCC7),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFF9DEDC),
    surface: Color(0xFF121316),
    onSurface: Color(0xFFE4E5E9),
    onSurfaceVariant: Color(0xFFB0B4BC),
    outline: Color(0xFF7A7F88),
    outlineVariant: Color(0xFF3C3F46),
    surfaceContainerLowest: Color(0xFF0D0E10),
    surfaceContainerLow: Color(0xFF1A1B1F),
    surfaceContainer: Color(0xFF1E1F24),
    surfaceContainerHigh: Color(0xFF282A2F),
    surfaceContainerHighest: Color(0xFF32343A),
  );
}
