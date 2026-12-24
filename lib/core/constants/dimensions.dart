import 'package:flutter/material.dart';

/// Centralized layout spacing, padding, margin, and border radius tokens.
class AppDimensions {
  // Spacing (Padding/Margin)
  static const double s4 = 4.0;
  static const double s6 = 6.0;
  static const double s8 = 8.0;
  static const double s10 = 10.0;
  static const double s12 = 12.0;
  static const double s14 = 14.0;
  static const double s16 = 16.0;
  static const double s20 = 20.0;
  static const double s24 = 24.0;
  static const double s28 = 28.0;
  static const double s32 = 32.0;
  static const double s36 = 36.0;
  static const double s40 = 40.0;
  static const double s48 = 48.0;
  static const double s64 = 64.0;

  // Unified layout scale (4, 8, 12, 16, 24, 32)
  static const double sectionGap = s24;
  static const double cardGap = s12;
  static const double cardPadding = s16;
  static const double screenPadding = s16;
  static const double bottomNavHeight = 72.0;
  static const double bottomNavClearance = bottomNavHeight + 16.0;

  // Border Radii
  static const double r6 = 6.0;
  static const double r8 = 8.0;
  static const double r10 = 10.0;
  static const double r12 = 12.0;
  static const double r14 = 14.0;
  static const double r16 = 16.0;
  static const double r20 = 20.0;
  static const double r24 = 24.0;
  static const double r28 = 28.0;
  static const double r32 = 32.0;
  static const double r36 = 36.0;

  // Icon Sizes
  static const double iconSmall = 16.0;
  static const double iconMedium = 20.0;
  static const double iconLarge = 24.0;
  static const double iconExtraLarge = 32.0;

  // Common Layout Padding EdgeInsets
  static const EdgeInsets paddingAll4 = EdgeInsets.all(s4);
  static const EdgeInsets paddingAll8 = EdgeInsets.all(s8);
  static const EdgeInsets paddingAll12 = EdgeInsets.all(s12);
  static const EdgeInsets paddingAll16 = EdgeInsets.all(s16);
  static const EdgeInsets paddingAll20 = EdgeInsets.all(s20);
  static const EdgeInsets paddingAll24 = EdgeInsets.all(s24);
  static const EdgeInsets paddingAll28 = EdgeInsets.all(s28);

  static const EdgeInsets paddingHorizontal24 = EdgeInsets.symmetric(horizontal: s24);
  static const EdgeInsets paddingHorizontal28 = EdgeInsets.symmetric(horizontal: s28);
  static const EdgeInsets paddingVertical16 = EdgeInsets.symmetric(vertical: s16);
  static const EdgeInsets paddingVertical24 = EdgeInsets.symmetric(vertical: s24);
}
