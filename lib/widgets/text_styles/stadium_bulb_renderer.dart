import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/bitmap_fonts.dart';
import '../../models/text_style_config.dart';
import 'gradient_color.dart';

/// The parts of a bulb, from back to front. Only [light] has its colour.
enum BulbLayer { socket, light, shine }

class StadiumBulbPainter extends CustomPainter {
  final String text;
  final Color primaryColor;
  final List<Color>? gradientColors;
  final StadiumBulbConfig config;

  /// As in LEDMatrixPainter.
  final double minScale;

  /// Null draws all of them.
  final BulbLayer? layer;

  StadiumBulbPainter({
    required this.text,
    required this.primaryColor,
    this.gradientColors,
    required this.config,
    this.minScale = .2,
    this.layer,
  });

  /// One layer in white, which takes its colours from [lightIn].
  StadiumBulbPainter only(BulbLayer layer) => StadiumBulbPainter(
    text: text,
    primaryColor: Colors.white,
    config: config,
    minScale: minScale,
    layer: layer,
  );

  static const _charSpacing = 2; // bulbs
  static const _widthShare = 0.95;

  late final _glyphs = BitmapFonts.glyphs(text);
  late final _textWidthBulbs =
      _glyphs.length * BitmapFonts.charWidth +
      (_glyphs.length - 1) * _charSpacing;
  late final double _socketPadding = config.showSocket
      ? config.bulbSize.pixels * 0.15
      : 0;
  late final _totalBulbSize =
      config.bulbSize.pixels + config.bulbSpacing.pixels + _socketPadding;
  late final _textWidthPx =
      _textWidthBulbs * _totalBulbSize - config.bulbSpacing.pixels;

  /// A long text passes the edges of a canvas that is narrower than this.
  double get leastWidth => _textWidthPx * minScale / _widthShare;

  ({double radius, double each, double left, double top}) _placeIn(Size size) {
    final textHeightPx =
        BitmapFonts.charHeight * _totalBulbSize - config.bulbSpacing.pixels;
    final scale = math
        .min(
          size.width * _widthShare / _textWidthPx,
          size.height * 0.8 / textHeightPx,
        )
        .clamp(minScale, 2.0);
    return (
      radius: config.bulbSize.pixels * scale / 2,
      each: _totalBulbSize * scale,
      left: (size.width - _textWidthPx * scale) / 2,
      top: (size.height - textHeightPx * scale) / 2,
    );
  }

  /// How far the glow can pass the edges of a canvas of [size].
  double glowIn(Size size) => config.showGlow ? _placeIn(size).radius * 5 : 0;

  Color _colorAt(int charIndex, int col, {required bool isLit}) {
    final gradient = gradientColors;
    final color = gradient != null && gradient.length >= 2
        ? getGradientColor(
            (charIndex * BitmapFonts.charWidth + col) / (_textWidthBulbs - 1),
            gradient,
          )
        : primaryColor;
    return config.warmTint && isLit ? _applyWarmTint(color) : color;
  }

  /// The colours for a white [BulbLayer.light] over the whole [stage].
  Shader lightIn(Rect stage) {
    final place = _placeIn(stage.size);
    final colors = <Color>[], stops = <double>[];
    for (var charIndex = 0; charIndex < _glyphs.length; charIndex++) {
      for (var col = 0; col < BitmapFonts.charWidth; col++) {
        final column = charIndex * (BitmapFonts.charWidth + _charSpacing) + col;
        colors.add(_colorAt(charIndex, col, isLit: true));
        stops.add(
          (place.left + column * place.each + place.radius) / stage.width,
        );
      }
    }
    return LinearGradient(
      colors: colors.isEmpty ? [primaryColor, primaryColor] : colors,
      stops: colors.isEmpty ? null : stops,
    ).createShader(stage);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_glyphs.isEmpty) return;
    final (:radius, :each, :left, :top) = _placeIn(size);
    bool draws(BulbLayer part) => layer == null || layer == part;

    for (var charIndex = 0; charIndex < _glyphs.length; charIndex++) {
      final charLeft =
          left + charIndex * (BitmapFonts.charWidth + _charSpacing) * each;
      for (var row = 0; row < BitmapFonts.charHeight; row++) {
        for (var col = 0; col < BitmapFonts.charWidth; col++) {
          final isLit = BitmapFonts.isDotLit(_glyphs[charIndex], row, col);
          final center = Offset(
            charLeft + col * each + radius,
            top + row * each + radius,
          );
          if (config.showSocket && draws(BulbLayer.socket)) {
            _drawSocket(canvas, center, radius, isLit);
          }
          if (draws(BulbLayer.light)) {
            final color = _colorAt(charIndex, col, isLit: isLit);
            if (isLit) {
              if (config.showGlow) _drawGlow(canvas, center, radius, color);
              canvas.drawCircle(center, radius * 0.9, Paint()..color = color);
            } else {
              _drawUnlitBulb(canvas, center, radius, color);
            }
          }
          if (draws(BulbLayer.shine)) {
            isLit
                ? _drawShine(canvas, center, radius)
                : _drawUnlitShine(canvas, center, radius);
          }
        }
      }
    }
  }

  Color _applyWarmTint(Color color) {
    final hsl = HSLColor.fromColor(color);
    final warmHue = (hsl.hue + 15) % 360;
    final warmSaturation = (hsl.saturation * 1.1).clamp(0.0, 1.0);
    final warmLightness = (hsl.lightness * 1.05).clamp(0.0, 1.0);
    return hsl
        .withHue(warmHue)
        .withSaturation(warmSaturation)
        .withLightness(warmLightness)
        .toColor();
  }

  void _drawSocket(Canvas canvas, Offset center, double radius, bool isLit) {
    final socketRadius = radius * 1.2;

    final outerRingPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.3),
        radius: 1.0,
        colors: [
          Colors.grey.shade400,
          Colors.grey.shade600,
          Colors.grey.shade800,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: socketRadius));

    canvas.drawCircle(center, socketRadius, outerRingPaint);

    final innerRingPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.grey.shade900;
    canvas.drawCircle(center, radius * 1.05, innerRingPaint);

    final basePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = isLit ? Colors.grey.shade800 : Colors.grey.shade900;
    canvas.drawCircle(center, radius * 0.95, basePaint);
  }

  void _drawGlow(Canvas canvas, Offset center, double radius, Color color) {
    final glowLayers = [
      (radius * 2.5, 0.15 * config.glowIntensity),
      (radius * 2.0, 0.25 * config.glowIntensity),
      (radius * 1.6, 0.35 * config.glowIntensity),
    ];

    for (final (glowRadius, alpha) in glowLayers) {
      final glowPaint = Paint()
        ..style = PaintingStyle.fill
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, glowRadius * 0.4)
        ..color = color.withValues(alpha: alpha);
      canvas.drawCircle(center, glowRadius, glowPaint);
    }
  }

  /// Makes a flat lit bulb round: white at the top left, dark at the edge.
  void _drawShine(Canvas canvas, Offset center, double radius) {
    final paint = Paint()..style = PaintingStyle.fill;

    final gradient = RadialGradient(
      center: const Alignment(-0.4, -0.4),
      radius: 0.9,
      colors: [
        Colors.white.withValues(alpha: 0.6),
        Colors.white.withValues(alpha: 0.3),
        Colors.white.withValues(alpha: 0),
        Colors.black.withValues(alpha: 0),
        Colors.black.withValues(alpha: 0.2),
      ],
      stops: const [0.0, 0.2, 0.6, 0.6, 1.0],
    );

    paint.shader = gradient.createShader(
      Rect.fromCircle(center: center, radius: radius),
    );
    canvas.drawCircle(center, radius * 0.9, paint);

    final highlightPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white.withValues(alpha: 0.7);
    canvas.drawCircle(
      Offset(center.dx - radius * 0.3, center.dy - radius * 0.3),
      radius * 0.2,
      highlightPaint,
    );

    final highlight2Paint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white.withValues(alpha: 0.4);
    canvas.drawCircle(
      Offset(center.dx - radius * 0.15, center.dy - radius * 0.45),
      radius * 0.1,
      highlight2Paint,
    );

    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.08
      ..color = Colors.white.withValues(alpha: 0.3);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.85),
      -2.5,
      1.5,
      false,
      edgePaint,
    );
  }

  void _drawUnlitBulb(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final paint = Paint()..style = PaintingStyle.fill;

    final gradient = RadialGradient(
      center: const Alignment(-0.3, -0.3),
      radius: 0.9,
      colors: [
        color.withValues(alpha: config.unlitOpacity * 2),
        color.withValues(alpha: config.unlitOpacity * 1.2),
        color.withValues(alpha: config.unlitOpacity * 0.5),
      ],
      stops: const [0.0, 0.5, 1.0],
    );

    paint.shader = gradient.createShader(
      Rect.fromCircle(center: center, radius: radius),
    );
    canvas.drawCircle(center, radius * 0.9, paint);
  }

  void _drawUnlitShine(Canvas canvas, Offset center, double radius) {
    final reflectPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white.withValues(alpha: 0.05);
    canvas.drawCircle(
      Offset(center.dx - radius * 0.25, center.dy - radius * 0.25),
      radius * 0.15,
      reflectPaint,
    );
  }

  @override
  bool shouldRepaint(StadiumBulbPainter oldDelegate) {
    return text != oldDelegate.text ||
        primaryColor != oldDelegate.primaryColor ||
        gradientColors != oldDelegate.gradientColors ||
        config != oldDelegate.config ||
        minScale != oldDelegate.minScale ||
        layer != oldDelegate.layer;
  }
}
