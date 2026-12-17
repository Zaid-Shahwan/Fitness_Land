import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Shows the Fitness Land logo, using the light or dark variant to match
/// the current theme.
///
/// Files: `assets/branding/logo.png` (for light backgrounds) and
/// `assets/branding/logo_dark.png` (charcoal parts lightened for dark
/// backgrounds). If a file is missing, a clearly marked placeholder is shown.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 120});

  static const String lightAsset = 'assets/branding/logo.png';
  static const String darkAsset = 'assets/branding/logo_dark.png';

  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      isDark ? darkAsset : lightAsset,
      height: height,
      cacheHeight: (height * MediaQuery.devicePixelRatioOf(context)).round(),
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          _LogoPlaceholder(height: height),
    );
  }
}

class _LogoPlaceholder extends StatelessWidget {
  const _LogoPlaceholder({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: height,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fitness_center, size: height * 0.4, color: scheme.primary),
          const SizedBox(height: 8),
          Text(l10n.appName, style: Theme.of(context).textTheme.headlineSmall),
          Text(
            l10n.logoPlaceholderNotice,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
