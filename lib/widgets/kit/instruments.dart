import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'history_chart.dart';

Paint strokePaint(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width;

/// Take [font] from AppFont.of(context): a plain AppText style has no family.
TextPainter paintedText(
  String words,
  Color color, {
  required TextStyle font,
  required TextScaler scaler,
}) => TextPainter(
  text: TextSpan(
    text: words,
    style: font.copyWith(color: color),
  ),
  textDirection: TextDirection.ltr,
  textScaler: scaler,
)..layout();

/// In degrees.
const levelTolerance = .5;

double tiltOf(double pitch, double roll) =>
    math.sqrt(pitch * pitch + roll * roll);

/// [each] is pixels per degree. The bubble moves to the high side, as in a real
/// level.
Offset bubbleOffset(
  double pitch,
  double roll, {
  required double each,
  required double limit,
}) {
  final at = Offset(-roll, -pitch) * each;
  return at.distance > limit ? at * (limit / at.distance) : at;
}

class AccelerationRuler extends StatelessWidget {
  const AccelerationRuler({super.key, required this.value});

  /// m/s², below zero when braking.
  final double value;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RulerPainter(
      value,
      AppFont.of(context),
      MediaQuery.textScalerOf(context),
    ),
    size: Size.infinite,
  );
}

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.value, this.font, this.scaler);

  final double value;
  final TextStyle font;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.acceleration.tileColors;
    TextPainter text(String words) =>
        paintedText(words, colors.muted, font: font, scaler: scaler);
    const edge = AppSpace.tile;
    final left = text('Braking'), zero = text('0'), right = text('Speeding up');
    final words = size.height - edge + 4 - left.height;
    final y = size.height - 16 - left.height;
    final middle = size.width / 2, each = (middle - edge) / 4;
    for (var half = -8; half <= 8; half++) {
      final x = middle + half * each / 2;
      canvas.drawLine(
        Offset(x, y),
        Offset(x, y - (half.isOdd ? 6 : 10)),
        strokePaint(colors.tick, 1.5),
      );
    }
    left.paint(canvas, Offset(edge, words));
    // Large words need the place of the zero.
    if (middle + zero.width < size.width - edge - right.width) {
      zero.paint(canvas, Offset(middle - zero.width / 2, words));
    }
    right.paint(canvas, Offset(size.width - edge - right.width, words));
    final x = middle + each * value.clamp(-4, 4);
    canvas
      ..drawLine(
        Offset(middle, y - 5),
        Offset(x, y - 5),
        strokePaint(colors.area, 10),
      )
      ..drawLine(
        Offset(x, y),
        Offset(x, y - 22),
        strokePaint(colors.ink, 4)..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.value != value || old.scaler != scaler;
}
