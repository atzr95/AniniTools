import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/bitmap_fonts.dart';
import '../../models/text_style_config.dart';
import 'gradient_color.dart';

class PixelRetroPainter extends CustomPainter {
  final String text;
  final Color primaryColor;
  final List<Color>? gradientColors;
  final PixelRetroConfig config;

  /// As in LEDMatrixPainter.
  final double minScale;

  PixelRetroPainter({
    required this.text,
    required this.primaryColor,
    this.gradientColors,
    required this.config,
    this.minScale = .5,
  });

  static const _charSpacing = 1; // font pixels
  static const _widthShare = .95;

  late final _glyphs = BitmapFonts.glyphs(text);
  late final _textWidthPixels =
      _glyphs.length * (BitmapFonts.charWidth + _charSpacing) - _charSpacing;

  /// A long text passes the edges of a canvas that is narrower than this.
  double get leastWidth =>
      _textWidthPixels * config.pixelSize.pixels * minScale / _widthShare;

  @override
  void paint(Canvas canvas, Size size) {
    final glyphs = _glyphs;
    if (glyphs.isEmpty) return;

    final pixelSize = config.pixelSize.pixels;

    const charWidth = BitmapFonts.charWidth;
    const charHeight = BitmapFonts.charHeight;
    const charSpacing = _charSpacing;

    final textWidthPixels = _textWidthPixels;
    final textHeightPixels = charHeight;

    final textWidthPx = textWidthPixels * pixelSize;
    final textHeightPx = textHeightPixels * pixelSize;

    final availableWidth = size.width * _widthShare;
    final availableHeight = size.height * 0.8;
    final scaleX = availableWidth / textWidthPx;
    final scaleY = availableHeight / textHeightPx;
    final scale = math.min(scaleX, scaleY);

    final finalScale = scale.clamp(minScale, 4.0);

    final scaledPixelSize = pixelSize * finalScale;

    final scaledTextWidth = textWidthPixels * scaledPixelSize;
    final scaledTextHeight = textHeightPixels * scaledPixelSize;
    final startX = (size.width - scaledTextWidth) / 2;
    final startY = (size.height - scaledTextHeight) / 2;

    final pixelPaint = Paint()..style = PaintingStyle.fill;

    double charStartX = startX;
    for (int charIndex = 0; charIndex < glyphs.length; charIndex++) {
      final char = glyphs[charIndex];

      for (int row = 0; row < charHeight; row++) {
        for (int col = 0; col < charWidth; col++) {
          final isLit = BitmapFonts.isDotLit(char, row, col);

          if (isLit) {
            final pixelX = charStartX + col * scaledPixelSize;
            final pixelY = startY + row * scaledPixelSize;

            Color pixelColor;
            if (gradientColors != null && gradientColors!.length >= 2) {
              final gradientPos =
                  (charIndex * charWidth + col) / (textWidthPixels - 1);
              pixelColor = getGradientColor(gradientPos, gradientColors!);
            } else {
              pixelColor = primaryColor;
            }

            if (config.chromaShift) {
              _drawChromaShiftPixel(
                canvas,
                pixelX,
                pixelY,
                scaledPixelSize,
                pixelColor,
              );
            } else {
              pixelPaint.color = pixelColor;
              canvas.drawRect(
                Rect.fromLTWH(pixelX, pixelY, scaledPixelSize, scaledPixelSize),
                pixelPaint,
              );
            }
          }
        }
      }

      charStartX += (charWidth + charSpacing) * scaledPixelSize;
    }
  }

  void _drawChromaShiftPixel(
    Canvas canvas,
    double x,
    double y,
    double size,
    Color color,
  ) {
    final paint = Paint()..style = PaintingStyle.fill;
    final shift = size * 0.15;

    paint.color = Color.fromARGB(
      (color.a * 255).round(),
      255,
      0,
      0,
    ).withValues(alpha: 0.7);
    canvas.drawRect(Rect.fromLTWH(x - shift, y, size, size), paint);

    paint.color = Color.fromARGB(
      (color.a * 255).round(),
      0,
      255,
      0,
    ).withValues(alpha: 0.7);
    canvas.drawRect(Rect.fromLTWH(x, y, size, size), paint);

    paint.color = Color.fromARGB(
      (color.a * 255).round(),
      0,
      0,
      255,
    ).withValues(alpha: 0.7);
    canvas.drawRect(Rect.fromLTWH(x + shift, y, size, size), paint);

    paint.color = color.withValues(alpha: 0.5);
    canvas.drawRect(Rect.fromLTWH(x, y, size, size), paint);
  }

  @override
  bool shouldRepaint(PixelRetroPainter oldDelegate) {
    return text != oldDelegate.text ||
        primaryColor != oldDelegate.primaryColor ||
        gradientColors != oldDelegate.gradientColors ||
        minScale != oldDelegate.minScale ||
        config != oldDelegate.config;
  }
}

/// The glass of the old TV. It stands still while the text moves behind it.
class PixelScreenPainter extends CustomPainter {
  const PixelScreenPainter(this.config);

  final PixelRetroConfig config;

  @override
  void paint(Canvas canvas, Size size) {
    if (config.showScanlines) _drawScanlines(canvas, size);
    if (config.showCrtCurve) _drawCrtCurve(canvas, size);
  }

  void _drawScanlines(Canvas canvas, Size size) {
    final scanlinePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.black.withValues(alpha: config.scanlineOpacity);

    final scanlineHeight = 1.0;
    final scanlineSpacing = 3.0;

    for (double y = 0; y < size.height; y += scanlineSpacing) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, scanlineHeight),
        scanlinePaint,
      );
    }
  }

  void _drawCrtCurve(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.max(size.width, size.height) * 0.7;

    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.3),
          Colors.black.withValues(alpha: 0.6),
        ],
        stops: const [0.5, 0.8, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(PixelScreenPainter old) => config != old.config;
}
