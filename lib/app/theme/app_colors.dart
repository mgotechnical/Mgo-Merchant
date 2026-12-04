import 'package:flutter/material.dart';

import '../../core/models/tone.dart';

/// MGO brand palette applied to a light, clean surface system.
///
/// Gold is never used for text or thin icons on light surfaces (about 2.4:1 on
/// white). Use [goldInk] there.
abstract final class AppColors {
  // Brand
  static const royal = Color(0xFF011F18);
  static const royalMid = Color(0xFF0A2B20);
  static const royalHigh = Color(0xFF123528);
  static const gold = Color(0xFFC9A227);
  static const goldLight = Color(0xFFE6C55C);
  static const goldInk = Color(0xFF7A6012);
  static const goldTint = Color(0xFFF6EDD0);
  static const onDark = Color(0xFFF7F1DC);
  static const onDarkMuted = Color(0xFFC4D3CB);

  // Surfaces and text
  static const background = Color(0xFFF6F3EA);
  static const card = Color(0xFFFFFFFF);
  static const fieldFill = Color(0xFFF1F0EA);
  static const ink = Color(0xFF14201C);
  static const inkMuted = Color(0xFF55635E);
  static const inkHint = Color(0xFF5F6C67);
  static const hairline = Color(0xFFE4E1D8);

  /// Edge of an input, and of one that cannot be changed.
  static const fieldBorder = Color(0xFFD8D3C4);
  static const fieldDisabled = Color(0xFFF3F1EA);
  static const danger = Color(0xFFA32020);

  // Chart series (on white)
  static const chartViews = Color(0xFF0F5A45);
  static const chartTouches = Color(0xFF9A7B1A);
  static const chartContacts = Color(0xFF2F6DB5);

  // Solid stat tiles
  static const tileViews = Color(0xFF0F4B3A);
  static const tileTouches = Color(0xFFE6C55C);
  static const tileContacts = Color(0xFF24558F);

  /// Warm edge around cards.
  static const cardEdge = Color(0xFFE9E4D5);

  /// A close shadow for the edge and a wide faint one for lift.
  static const cardShadow = [
    BoxShadow(color: Color(0x0D2A2410), blurRadius: 3, offset: Offset(0, 1)),
    BoxShadow(
      color: Color(0x14403414),
      blurRadius: 20,
      offset: Offset(0, 8),
      spreadRadius: -8,
    ),
  ];

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF7E29C), Color(0xFFDDB946), Color(0xFFC49A25)],
  );

  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF17483A), royalHigh, royal],
    stops: [0, 0.45, 1],
  );
}

extension ToneColors on Tone {
  Color get foreground => switch (this) {
    Tone.success => const Color(0xFF1B5E20),
    Tone.pending => const Color(0xFF7A4F00),
    Tone.danger => AppColors.danger,
    Tone.paused => const Color(0xFF34495E),
    Tone.sold => const Color(0xFF0A4A3A),
    Tone.booked => const Color(0xFF5B3A8E),
    Tone.neutral => const Color(0xFF4A4F4C),
  };

  Color get background => switch (this) {
    Tone.success => const Color(0xFFE7F2E8),
    Tone.pending => const Color(0xFFFFF1D1),
    Tone.danger => const Color(0xFFFBE9E7),
    Tone.paused => const Color(0xFFE8EDF2),
    Tone.sold => const Color(0xFFDCEDE7),
    Tone.booked => const Color(0xFFEFE8F8),
    Tone.neutral => const Color(0xFFECEDEA),
  };
}
