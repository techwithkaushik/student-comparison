import 'package:flutter/material.dart';

/// One palette for the comparison table, source details and review dialog.
abstract final class ComparisonColors {
  static const header = Color(0xFF006560);
  static const mint = Color(0xFFE6FAF5);
  static const psp = Color(0xFF2D226A);
  static const udise = Color(0xFF064C49);
  static const label = Color(0xFF414454);
  static const error = Color(0xFFA20E2B);
  static const rose = Color(0xFFFFE7ED);
  static const marker = Color(0xFFD71942);
  static const rule = Color(0xFFD6E3E3);

  static BoxDecoration line(bool mismatch) => BoxDecoration(
    color: mismatch ? rose : null,
    border: Border(
      bottom: const BorderSide(color: rule, width: .6),
      left: mismatch ? const BorderSide(color: marker, width: 2.5) : BorderSide.none,
    ),
  );
}
