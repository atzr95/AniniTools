import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../data/bitmap_fonts.dart';
import '../../models/text_style_config.dart';
import 'gradient_color.dart';

/// One bit for each lit segment, A (bit 0) to G (bit 6):
///    AAA
///   F   B
///   F   B
///    GGG
///   E   C
///   E   C
///    DDD
class SevenSegmentData {
  // Letters that 7 segments cannot show use a lowercase or the nearest shape.
  static const Map<String, int> patterns = {
    '0': 0x3F,
    '1': 0x06,
    '2': 0x5B,
    '3': 0x4F,
    '4': 0x66,
    '5': 0x6D,
    '6': 0x7D,
    '7': 0x07,
    '8': 0x7F,
    '9': 0x6F,
    'A': 0x77,
    'B': 0x7C,
    'C': 0x39,
    'D': 0x5E,
    'E': 0x79,
    'F': 0x71,
    'G': 0x3D,
    'H': 0x76,
    'I': 0x06,
    'J': 0x1E,
    'K': 0x76,
    'L': 0x38,
    'M': 0x37,
    'N': 0x54,
    'O': 0x3F,
    'P': 0x73,
    'Q': 0x67,
    'R': 0x50,
    'S': 0x6D,
    'T': 0x78,
    'U': 0x3E,
    'V': 0x3E,
    'W': 0x3E,
    'X': 0x76,
    'Y': 0x6E,
    'Z': 0x5B,
    ' ': 0x00,
    '-': 0x40,
    '_': 0x08,
    // No segments: _drawSpecialChar draws the dots.
    '.': 0x00,
    ':': 0x00,
  };

  static int getPattern(String char) => patterns[char.toUpperCase()] ?? 0x00;

  /// Without a pattern a character stays dark.
  static bool has(String char) => patterns.containsKey(char.toUpperCase());

  static bool isSegmentOn(int pattern, int segmentIndex) {
    return (pattern & (1 << segmentIndex)) != 0;
  }
}

class SevenSegmentPainter extends CustomPainter {
  final String text;
  final Color primaryColor;
  final List<Color>? gradientColors;
  final SevenSegmentConfig config;

  // Both segment ratios are relative to the character height.
  static const double segmentLengthRatio = 0.35;
  static const double segmentWidthRatio = 0.12;
  static const double charAspectRatio = 0.6; // width/height

  SevenSegmentPainter({
    required this.text,
    required this.primaryColor,
    this.gradientColors,
    required this.config,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final glyphs = BitmapFonts.glyphs(text);
    if (glyphs.isEmpty) return;

    final availableWidth = size.width * 0.95;
    final availableHeight = size.height * 0.8;

    final charWidth = availableWidth / glyphs.length;
    final charHeight = charWidth / charAspectRatio;

    final finalCharHeight = math.min(charHeight, availableHeight);
    final finalCharWidth = finalCharHeight * charAspectRatio;

    final totalWidth = finalCharWidth * glyphs.length;
    final startX = (size.width - totalWidth) / 2;
    final startY = (size.height - finalCharHeight) / 2;

    final segmentLength = finalCharHeight * segmentLengthRatio;
    final segmentWidth =
        finalCharHeight * segmentWidthRatio * config.thickness.multiplier;

    for (final (i, char) in glyphs.indexed) {
      final charX = startX + i * finalCharWidth;
      final charY = startY;

      Color charColor;
      if (gradientColors != null && gradientColors!.length >= 2) {
        final gradientPos = i / math.max(glyphs.length - 1, 1);
        charColor = getGradientColor(gradientPos, gradientColors!);
      } else {
        charColor = primaryColor;
      }

      final pattern = SevenSegmentData.getPattern(char);

      _drawCharacter(
        canvas,
        charX,
        charY,
        finalCharWidth,
        finalCharHeight,
        segmentLength,
        segmentWidth,
        pattern,
        charColor,
      );

      if (char == '.' || char == ':') {
        _drawSpecialChar(
          canvas,
          char,
          charX,
          charY,
          finalCharWidth,
          finalCharHeight,
          segmentWidth,
          charColor,
        );
      }
    }
  }

  void _drawCharacter(
    Canvas canvas,
    double x,
    double y,
    double charWidth,
    double charHeight,
    double segLength,
    double segWidth,
    int pattern,
    Color color,
  ) {
    final horizontalPadding = (charWidth - segLength) / 2;
    final verticalSegLength = (charHeight - segWidth * 3) / 2;

    _drawSegment(
      canvas,
      x + horizontalPadding,
      y,
      segLength,
      segWidth,
      true,
      SevenSegmentData.isSegmentOn(pattern, 0),
      color,
    );

    _drawSegment(
      canvas,
      x + horizontalPadding + segLength - segWidth,
      y + segWidth,
      verticalSegLength,
      segWidth,
      false,
      SevenSegmentData.isSegmentOn(pattern, 1),
      color,
    );

    _drawSegment(
      canvas,
      x + horizontalPadding + segLength - segWidth,
      y + segWidth * 2 + verticalSegLength,
      verticalSegLength,
      segWidth,
      false,
      SevenSegmentData.isSegmentOn(pattern, 2),
      color,
    );

    _drawSegment(
      canvas,
      x + horizontalPadding,
      y + charHeight - segWidth,
      segLength,
      segWidth,
      true,
      SevenSegmentData.isSegmentOn(pattern, 3),
      color,
    );

    _drawSegment(
      canvas,
      x + horizontalPadding,
      y + segWidth * 2 + verticalSegLength,
      verticalSegLength,
      segWidth,
      false,
      SevenSegmentData.isSegmentOn(pattern, 4),
      color,
    );

    _drawSegment(
      canvas,
      x + horizontalPadding,
      y + segWidth,
      verticalSegLength,
      segWidth,
      false,
      SevenSegmentData.isSegmentOn(pattern, 5),
      color,
    );

    _drawSegment(
      canvas,
      x + horizontalPadding,
      y + segWidth + verticalSegLength,
      segLength,
      segWidth,
      true,
      SevenSegmentData.isSegmentOn(pattern, 6),
      color,
    );
  }

  void _drawSegment(
    Canvas canvas,
    double x,
    double y,
    double length,
    double width,
    bool horizontal,
    bool isOn,
    Color color,
  ) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..color = isOn
          ? color
          : color.withValues(alpha: config.offSegmentOpacity);

    final path = Path();

    if (config.style == SegmentStyle.rounded) {
      // "Rounded" draws pointed ends.
      if (horizontal) {
        final halfWidth = width / 2;
        path.moveTo(x + length, y + halfWidth);
        path.lineTo(x + length - halfWidth, y);
        path.lineTo(x + halfWidth, y);
        path.lineTo(x, y + halfWidth);
        path.lineTo(x + halfWidth, y + width);
        path.lineTo(x + length - halfWidth, y + width);
        path.close();
      } else {
        final halfWidth = width / 2;
        path.moveTo(x + halfWidth, y);
        path.lineTo(x + width, y + halfWidth);
        path.lineTo(x + width, y + length - halfWidth);
        path.lineTo(x + halfWidth, y + length);
        path.lineTo(x, y + length - halfWidth);
        path.lineTo(x, y + halfWidth);
        path.close();
      }
    } else {
      if (horizontal) {
        canvas.drawRect(Rect.fromLTWH(x, y, length, width), paint);
        return;
      } else {
        canvas.drawRect(Rect.fromLTWH(x, y, width, length), paint);
        return;
      }
    }

    canvas.drawPath(path, paint);
  }

  void _drawSpecialChar(
    Canvas canvas,
    String char,
    double x,
    double y,
    double charWidth,
    double charHeight,
    double dotSize,
    Color color,
  ) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..color = color;

    if (char == '.') {
      canvas.drawCircle(
        Offset(x + charWidth - dotSize, y + charHeight - dotSize),
        dotSize / 2,
        paint,
      );
    } else if (char == ':') {
      final centerX = x + charWidth / 2;
      canvas.drawCircle(
        Offset(centerX, y + charHeight * 0.3),
        dotSize / 2,
        paint,
      );
      canvas.drawCircle(
        Offset(centerX, y + charHeight * 0.7),
        dotSize / 2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(SevenSegmentPainter oldDelegate) {
    return text != oldDelegate.text ||
        primaryColor != oldDelegate.primaryColor ||
        gradientColors != oldDelegate.gradientColors ||
        config != oldDelegate.config;
  }
}
