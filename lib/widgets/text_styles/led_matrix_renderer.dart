import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../../data/bitmap_fonts.dart';
import '../../models/text_style_config.dart';
import 'gradient_color.dart';

class LEDMatrixPainter extends CustomPainter {
  final String text;
  final Color primaryColor;
  final List<Color>? gradientColors;
  final LEDMatrixConfig config;

  /// A text that needs a smaller scale than this passes the edges.
  final double minScale;

  /// For a sign that scrolls: unlit dots also one panel before and after it,
  /// so its edge never shows.
  final Axis? scrolls;

  LEDMatrixPainter({
    required this.text,
    required this.primaryColor,
    this.gradientColors,
    required this.config,
    this.minScale = .5,
    this.scrolls,
  });

  static const _spacing = 2.0;
  static const _widthShare = .95;

  late final _glyphs = BitmapFonts.glyphs(text);
  late final _totalDotSize = config.dotSize.pixels + _spacing;

  /// One dot stands between two characters.
  late final _textWidthDots = _glyphs.length * (BitmapFonts.charWidth + 1) - 1;
  late final _textWidthPx = _textWidthDots * _totalDotSize - _spacing;

  /// A long text passes the edges of a canvas that is narrower than this.
  double get leastWidth => _textWidthPx * minScale / _widthShare;

  @override
  void paint(Canvas canvas, Size size) {
    final glyphs = _glyphs;
    if (glyphs.isEmpty) return;

    final dotSize = config.dotSize.pixels;
    const spacing = _spacing;
    final totalDotSize = _totalDotSize;

    const charWidth = BitmapFonts.charWidth;
    const charHeight = BitmapFonts.charHeight;
    const charSpacing = 1; // dots

    final textWidthDots = _textWidthDots;
    final textHeightDots = charHeight;

    final textWidthPx = _textWidthPx;
    final textHeightPx = textHeightDots * totalDotSize - spacing;

    final availableWidth = size.width * _widthShare;
    final availableHeight = size.height * 0.8;
    final scaleX = availableWidth / textWidthPx;
    final scaleY = availableHeight / textHeightPx;
    final scale = math.min(scaleX, scaleY);

    final finalScale = scale.clamp(minScale, 3.0);

    final scaledDotSize = dotSize * finalScale;
    final scaledSpacing = spacing * finalScale;
    final scaledTotalDotSize = scaledDotSize + scaledSpacing;

    final scaledTextWidth = textWidthDots * scaledTotalDotSize - scaledSpacing;
    final scaledTextHeight =
        textHeightDots * scaledTotalDotSize - scaledSpacing;
    final startX = (size.width - scaledTextWidth) / 2;
    final startY = (size.height - scaledTextHeight) / 2;

    final litPaint = Paint()..style = PaintingStyle.fill;

    Color colorAt(double position) =>
        gradientColors != null && gradientColors!.length >= 2
        ? getGradientColor(position, gradientColors!)
        : primaryColor;

    // One draw call per column, as unlit dots fill the whole panel. Rounded
    // ones are drawn square: at this size you cannot see it.
    if (config.unlitOpacity > 0) {
      final unlitPaint = Paint()
        ..strokeWidth = scaledDotSize
        ..strokeCap = config.dotShape == LEDDotShape.circle
            ? StrokeCap.round
            : StrokeCap.square;
      final moreX = scrolls == Axis.horizontal ? size.width : 0.0;
      final moreY = scrolls == Axis.vertical ? size.height : 0.0;
      // A long text passes the edges, its dots too.
      final side = math.max(startX, scaledTextWidth * (1 - _widthShare));
      final across = ((side + moreX) / scaledTotalDotSize).ceil();
      final top = -((startY + moreY) / scaledTotalDotSize).ceil();
      final half = scaledDotSize / 2;
      for (var col = -across; col < textWidthDots + across; col++) {
        final x = startX + col * scaledTotalDotSize + half;
        unlitPaint.color = colorAt(
          col / (textWidthDots - 1),
        ).withValues(alpha: config.unlitOpacity);
        canvas.drawPoints(PointMode.points, [
          for (
            var y = startY + top * scaledTotalDotSize + half;
            y < size.height + moreY + half;
            y += scaledTotalDotSize
          )
            Offset(x, y),
        ], unlitPaint);
      }
    }

    double charStartX = startX;
    for (int charIndex = 0; charIndex < glyphs.length; charIndex++) {
      final char = glyphs[charIndex];

      final emojiColor = config.useEmojiColors
          ? BitmapFonts.getEmojiColor(char)
          : null;

      for (int row = 0; row < charHeight; row++) {
        for (int col = 0; col < charWidth; col++) {
          if (!BitmapFonts.isDotLit(char, row, col)) continue;
          litPaint.color =
              emojiColor ??
              colorAt((charIndex * charWidth + col) / (textWidthDots - 1));
          _drawDot(
            canvas,
            charStartX + col * scaledTotalDotSize,
            startY + row * scaledTotalDotSize,
            scaledDotSize,
            litPaint,
          );
        }
      }

      charStartX += (charWidth + charSpacing) * scaledTotalDotSize;
    }
  }

  void _drawDot(Canvas canvas, double x, double y, double size, Paint paint) {
    final center = Offset(x + size / 2, y + size / 2);
    final radius = size / 2;

    switch (config.dotShape) {
      case LEDDotShape.circle:
        canvas.drawCircle(center, radius, paint);
        break;
      case LEDDotShape.square:
        canvas.drawRect(Rect.fromLTWH(x, y, size, size), paint);
        break;
      case LEDDotShape.roundedSquare:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, size, size),
            Radius.circular(radius * 0.3),
          ),
          paint,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(LEDMatrixPainter oldDelegate) {
    return text != oldDelegate.text ||
        primaryColor != oldDelegate.primaryColor ||
        gradientColors != oldDelegate.gradientColors ||
        config != oldDelegate.config ||
        minScale != oldDelegate.minScale ||
        scrolls != oldDelegate.scrolls;
  }
}
