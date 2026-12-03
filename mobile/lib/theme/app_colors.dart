import 'package:flutter/material.dart';

/// Official Campus Barta colors (from the university logo).
/// Do not change the official colors without permission.
class AppColors {
  AppColors._();

  // ---- Official palette ----
  static const Color primary = Color(0xFFE8A835); // Amber Orange
  static const Color charcoal = Color(0xFF231F20);
  static const Color gray = Color(0xFF808184); // Medium Gray
  static const Color white = Color(0xFFFFFFFF);
  static const Color offWhite = Color(0xFFF8F7F4); // Soft Off-White

  // ---- Dark mode shades derived from the official colors ----
  static const Color darkBackground = Color(0xFF181516); // darker charcoal
  static const Color darkSecondaryText = Color(0xFFA9AAAC); // lighter gray

  // ---- Light/dark overlays made from the palette ----
  static const Color lightDivider = Color(0x1F231F20); // charcoal 12%
  static const Color darkDivider = Color(0x24F8F7F4); // off-white 14%
  static const Color lightChip = Color(0x0F231F20); // charcoal 6%
  static const Color darkChip = Color(0x1AF8F7F4); // off-white 10%

  // ---- Error (the only color outside the palette) ----
  static const Color error = Color(0xFFB3261E);
  static const Color darkError = Color(0xFFF2B8B5);
}