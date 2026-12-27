import 'package:flutter/material.dart';

/// Semantic comparison colors shared by list, details and review.
class ComparisonColors {
  final ColorScheme scheme;
  final bool compact;

  ComparisonColors(BuildContext context)
      : scheme = Theme.of(context).colorScheme,
        compact = Theme.of(context).visualDensity.vertical < 0;

  bool get dark => scheme.brightness == Brightness.dark;
  Color get surface => scheme.surfaceContainerLowest;
  Color get header => dark ? scheme.primaryContainer : scheme.primary;
  Color get onHeader => dark ? scheme.onPrimaryContainer : scheme.onPrimary;
  Color get mint => Color.alphaBlend(scheme.primary.withValues(alpha: dark ? .10 : .065), surface);
  Color get psp => scheme.tertiary;
  Color get udise => dark ? scheme.primary : scheme.onPrimaryContainer;
  Color get label => scheme.onSurfaceVariant;
  Color get error => dark ? const Color(0xFFFFB4BD) : const Color(0xFFA20E2B);
  Color get rose => dark ? const Color(0xFF491D29) : const Color(0xFFFFE7ED);
  Color get marker => dark ? const Color(0xFFFF8598) : const Color(0xFFD71942);
  Color get rule => scheme.outlineVariant;
  Color get success => dark ? const Color(0xFF8BF4B0) : const Color(0xFF086235);
  Color get successFill => dark ? const Color(0xFF124833) : const Color(0xFFCCF3D9);
  Color get rteFill => dark ? const Color(0xFF59401B) : const Color(0xFFFFE5B4);
  double get spacing => compact ? 3 : 7;

  BoxDecoration line(bool mismatch) => BoxDecoration(
    color: mismatch ? rose : null,
    border: Border(
      bottom: BorderSide(color: rule, width: .6),
      left: mismatch ? BorderSide(color: marker, width: 2.5) : BorderSide.none,
    ),
  );
}
