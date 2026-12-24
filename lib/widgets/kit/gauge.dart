import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'history_chart.dart';
import 'instruments.dart';

/// Of most sensors. A needle moves for as long, so it never stands still.
const betweenReadings = Duration(milliseconds: 200);

/// Larger numbers would cover the scale of a round instrument.
TextScaler dialScaler(BuildContext context) =>
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);

/// [builder] gets 0 to 1 once, with the first reading after the screen opened.
class WakeUp extends StatefulWidget {
  const WakeUp({super.key, required this.ready, required this.builder});

  final bool ready;
  final Widget Function(double awake) builder;

  @override
  State<WakeUp> createState() => _WakeUpState();
}

class _WakeUpState extends State<WakeUp> {
  late bool _awake = widget.ready;

  @override
  void didUpdateWidget(WakeUp old) {
    super.didUpdateWidget(old);
    _awake |= widget.ready;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: _awake ? 1 : 0),
    duration: AppMotion.less(context)
        ? Duration.zero
        : const Duration(milliseconds: 900),
    curve: Curves.easeOutQuart,
    builder: (_, awake, _) => widget.builder(awake),
  );
}

/// The band is lit from [zero] to the needle.
class Gauge extends StatelessWidget {
  const Gauge({
    super.key,
    required this.colors,
    required this.min,
    required this.max,
    required this.value,
    required this.ticks,
    required this.small,
    double? zero,
    this.zones = const [],
    this.good,
    this.lit = true,
    this.ends,
    this.every = betweenReadings,
  }) : zero = zero ?? min;

  final InstrumentColors colors;
  final double min, max, zero;

  /// Null for an empty scale.
  final double? value;

  /// The long ticks and their words, in order.
  final List<(double, String)> ticks;

  /// From one short tick to the next.
  final double small;

  /// Where each zone ends and the next begins, with [min] and [max].
  final List<double> zones;
  final (double, double)? good;
  final bool lit;

  /// Words under both ends of the band.
  final (String, String)? ends;
  final Duration every;

  /// From straight up, clockwise.
  double _angle(double value) =>
      (-110 + 220 * (value.clamp(min, max) - min) / (max - min)) *
      math.pi /
      180;

  @override
  Widget build(BuildContext context) {
    final edge = AppLayout.of(context).edge;
    final below = ends == null
        ? 0.0
        : MediaQuery.textScalerOf(context).scale(AppSpace.item);
    final value = this.value, numbers = dialScaler(context);
    Widget hand(double? angle) => CustomPaint(
      painter: _HandPainter(this, angle, edge, below, numbers),
      size: Size.infinite,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _FacePainter(
            this,
            edge,
            below,
            AppFont.of(context),
            MediaQuery.textScalerOf(context),
            numbers,
          ),
        ),
        RepaintBoundary(
          child: WakeUp(
            ready: value != null,
            builder: (awake) => value == null
                ? hand(null)
                : TweenAnimationBuilder<double>(
                    tween: Tween(end: _angle(value)),
                    duration: AppMotion.less(context) ? Duration.zero : every,
                    builder: (_, angle, _) =>
                        hand(_angle(zero) + (angle - _angle(zero)) * awake),
                  ),
          ),
        ),
      ],
    );
  }

  ({Offset center, double radius, double thick}) _place(
    Size size,
    double edge,
    double below,
  ) {
    final free = size.height - below;
    final radius = [size.width / 2 - edge, free / 1.38, 250.0].reduce(math.min);
    return (
      center: Offset(size.width / 2, (free - radius * 1.38) / 2 + radius),
      radius: radius,
      thick: math.max(12, radius * .11),
    );
  }

  List<(double from, double to, double width)> _bands(double thick) {
    if (zones.isEmpty) return [(_angle(min), _angle(max), thick)];
    const gap = .8 * math.pi / 180;
    final last = zones.length - 2;
    return [
      for (var i = 0; i <= last; i++)
        (
          _angle(zones[i]) + (i > 0 ? gap : 0),
          _angle(zones[i + 1]) - (i < last ? gap : 0),
          thick * (.55 + .45 * i / last),
        ),
    ];
  }
}

Offset _at(double angle, double radius) =>
    Offset.fromDirection(angle - math.pi / 2, radius);

void _drawBand(
  Canvas canvas,
  double radius,
  (double from, double to, double width) band,
  Color color,
) => canvas.drawArc(
  Rect.fromCircle(center: Offset.zero, radius: radius),
  band.$1 - math.pi / 2,
  band.$2 - band.$1,
  false,
  strokePaint(color, band.$3),
);

/// Only what changes with the scale, so a reading does not repaint it.
class _FacePainter extends CustomPainter {
  _FacePainter(
    this.gauge,
    this.edge,
    this.below,
    this.font,
    this.scaler,
    this.numbers,
  );

  final Gauge gauge;
  final double edge, below;
  final TextStyle font;
  final TextScaler scaler, numbers;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = gauge.colors;
    final (:center, :radius, :thick) = gauge._place(size, edge, below);
    canvas.translate(center.dx, center.dy);
    for (final band in gauge._bands(thick)) {
      _drawBand(canvas, radius - thick / 2, band, colors.ghost);
    }
    if (gauge.good case (final from, final to)) {
      _drawBand(canvas, radius - thick / 2, (
        gauge._angle(from),
        gauge._angle(to),
        thick,
      ), AppColors.goodZone);
    }

    final inside = radius - thick - 6;
    void tick(double value, double length, Paint paint) => canvas.drawLine(
      _at(gauge._angle(value), inside),
      _at(gauge._angle(value), inside - length),
      paint,
    );
    final short = strokePaint(colors.tick, 1.5);
    for (
      var i = 0;
      gauge.min + i * gauge.small <= gauge.max + gauge.small / 1000;
      i++
    ) {
      tick(gauge.min + i * gauge.small, 6, short);
    }
    final words = [
      for (final (value, words) in gauge.ticks)
        (
          _at(gauge._angle(value), inside - 12 - numbers.scale(16)),
          paintedText(
            words,
            colors.text,
            font: font.copyWith(fontSize: radius > 130 ? 16 : 13, height: 1.2),
            scaler: numbers,
          ),
        ),
    ];
    Rect box(int i) => Rect.fromCenter(
      center: words[i].$1,
      width: words[i].$2.width + 4,
      height: words[i].$2.height,
    );
    final crowded = [
      for (var i = 1; i < words.length; i++) box(i).overlaps(box(i - 1)),
    ].contains(true);
    final hub = Rect.fromCircle(center: Offset.zero, radius: 13);
    for (final (i, (value, _)) in gauge.ticks.indexed) {
      tick(value, 12, strokePaint(colors.text, 2.5));
      final least = i == 0 || i == words.length - 1 || value == gauge.zero;
      if (crowded && !least || box(i).overlaps(hub)) continue;
      final (at, word) = words[i];
      word.paint(canvas, at - word.size.center(Offset.zero));
    }

    if (gauge.ends case (final low, final high)) {
      final tip = _at(gauge._angle(gauge.max), radius - thick / 2);
      final left = paintedText(low, colors.text, font: font, scaler: scaler);
      final right = paintedText(high, colors.text, font: font, scaler: scaler);
      final limit = size.width / 2 - edge;
      var from = math.max(-tip.dx - left.width / 2, -limit);
      var to = math.min(tip.dx + thick / 2, limit) - right.width;
      // Large words go out to the page edge.
      if (from + left.width + AppSpace.item > to) {
        from = -limit;
        to = limit - right.width;
      }
      left.paint(canvas, Offset(from, tip.dy + 16));
      right.paint(canvas, Offset(to, tip.dy + 16));
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.gauge.min != gauge.min ||
      old.gauge.max != gauge.max ||
      !listEquals(old.gauge.zones, gauge.zones) ||
      old.edge != edge ||
      old.scaler != scaler;
}

class _HandPainter extends CustomPainter {
  _HandPainter(this.gauge, this.angle, this.edge, this.below, this.numbers);

  final Gauge gauge;
  final double? angle;
  final double edge, below;
  final TextScaler numbers;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = gauge.colors, angle = this.angle;
    final (:center, :radius, :thick) = gauge._place(size, edge, below);
    canvas.translate(center.dx, center.dy);
    if (angle != null) {
      final zero = gauge._angle(gauge.zero);
      final low = math.min(zero, angle), high = math.max(zero, angle);
      if (gauge.lit) {
        for (final (from, to, width) in gauge._bands(thick)) {
          final start = math.max(from, low), end = math.min(to, high);
          if (end - start < .005) continue;
          final band = (start, end, width);
          _drawBand(canvas, radius - thick / 2, band, colors.ink);
        }
      }
      final length = math.max(22.0, radius - thick - 34 - numbers.scale(16));
      canvas
        ..save()
        ..rotate(angle)
        ..drawPath(
          Path()..addPolygon([
            const Offset(-6, 0),
            Offset(-2, -length),
            Offset(2, -length),
            const Offset(6, 0),
          ], true),
          Paint()..color = colors.text,
        )
        ..restore();
    }
    canvas
      ..drawCircle(Offset.zero, 11, Paint()..color = colors.text)
      ..drawCircle(Offset.zero, 4, Paint()..color = colors.page);
  }

  @override
  bool shouldRepaint(_HandPainter old) =>
      old.angle != angle ||
      old.gauge.min != gauge.min ||
      old.gauge.max != gauge.max ||
      !listEquals(old.gauge.zones, gauge.zones) ||
      old.edge != edge ||
      old.numbers != numbers;
}

class GaugeOverStrip extends StatelessWidget {
  const GaugeOverStrip({
    super.key,
    required this.gauge,
    required this.strip,
    this.part = .24,
    this.least = 44,
    this.most = 120,
    this.gap,
  });

  final Gauge gauge;

  /// Gets room for [gap] above its plot and for one line of words under it.
  final Widget strip;

  /// The plot of [strip]: [part] of the height, from [least] to [most] pixels.
  final double part, least, most;

  /// Room for the words of the highest line when null.
  final double? gap;

  @override
  Widget build(BuildContext context) {
    final words = MediaQuery.textScalerOf(context).scale(AppSpace.item);
    return CustomMultiChildLayout(
      delegate: _Under(this, (gap ?? words + 10) + words + 6),
      children: [
        LayoutId(id: #gauge, child: gauge),
        LayoutId(
          id: #strip,
          child: RepaintBoundary(child: strip),
        ),
      ],
    );
  }
}

class _Under extends MultiChildLayoutDelegate {
  _Under(this.parts, this.words);

  final GaugeOverStrip parts;
  final double words;

  @override
  void performLayout(Size size) {
    final strip =
        (size.height * parts.part).clamp(parts.least, parts.most) + words;
    final gauge = size.height - strip;
    layoutChild(#gauge, BoxConstraints.tight(Size(size.width, gauge)));
    positionChild(#gauge, Offset.zero);
    layoutChild(#strip, BoxConstraints.tight(Size(size.width, strip)));
    positionChild(#strip, Offset(0, gauge));
  }

  @override
  bool shouldRelayout(_Under old) => old.words != words;
}
