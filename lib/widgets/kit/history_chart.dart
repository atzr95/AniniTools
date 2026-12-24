import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import 'instruments.dart';
import 'strip.dart';

class ChartLine {
  const ChartLine(this.history, {this.color, this.label});

  final History history;

  /// The ink of the chart when null.
  final Color? color;
  final String? label;
}

class HistoryChart extends StatelessWidget {
  const HistoryChart({
    super.key,
    required this.lines,
    required this.min,
    required this.max,
    required this.colors,
    this.grid = const [],
  });

  /// With [top] the scale goes from zero to at least that, so noise stays low.
  factory HistoryChart.auto({
    Key? key,
    required History history,
    required InstrumentColors colors,
    int digits = 1,
    double? top,
  }) {
    var low = history.isEmpty || top != null ? 0.0 : history.min;
    var high = history.isEmpty ? 1.0 : math.max(history.max, top ?? low);
    // A flat line stays in the middle, and both labels differ.
    final least = math.pow(10, -digits).toDouble();
    if (high - low < least) {
      low -= least / 2;
      high += least / 2;
    }
    return HistoryChart(
      key: key,
      lines: [ChartLine(history)],
      min: low,
      max: high,
      colors: colors,
      grid: history.isEmpty
          ? const []
          : [
              (low, formatNumber(low, digits)),
              (high, formatNumber(high, digits)),
            ],
    );
  }

  final List<ChartLine> lines;
  final double min, max;
  final InstrumentColors colors;

  /// Empty words draw the line only.
  final List<(double, String)> grid;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HistoryPainter(
      this,
      MediaQuery.textScalerOf(context),
      AppFont.of(context),
    ),
    size: Size.infinite,
  );
}

abstract final class AppFont {
  static TextStyle of(BuildContext context) =>
      DefaultTextStyle.of(context).style.merge(AppText.label);
}

/// The time of the newest reading, so a paused chart keeps still.
DateTime _newest(Iterable<History> histories) => histories
    .where((history) => !history.isEmpty)
    .map((history) => history.samples.last.time)
    .fold(
      DateTime.fromMillisecondsSinceEpoch(0),
      (a, b) => a.isAfter(b) ? a : b,
    );

class _HistoryPainter extends CustomPainter {
  _HistoryPainter(this.chart, this.scaler, this.font);

  final HistoryChart chart;
  final TextScaler scaler;
  final TextStyle font;

  TextPainter _text(String text, Color color) =>
      paintedText(text, color, font: font, scaler: scaler);

  @override
  void paint(Canvas canvas, Size size) {
    final colors = chart.colors;
    final numbers = [
      for (final (value, words) in chart.grid)
        (value, _text(words, colors.muted)),
    ];
    final beside = numbers
        .map((number) => number.$2.width + AppSpace.tight)
        .fold(64.0, math.max);
    final foot = _text('60 s ago', colors.muted),
        now = _text('Now', colors.muted);
    final plot = math.max(size.width - beside, 1.0);
    const top = AppSpace.tight;
    final bottom = size.height - foot.height - AppSpace.tight;
    double y(double value) =>
        bottom -
        (bottom - top) *
            ((value.clamp(chart.min, chart.max) - chart.min) /
                (chart.max - chart.min));

    final newest = _newest(chart.lines.map((line) => line.history));
    final end = plot - 6;
    final runs = [
      for (final line in chart.lines)
        traceOf(line.history, width: end, y: y, now: newest),
    ];

    final line = Paint()
      ..color = colors.line
      ..strokeWidth = 1;
    for (final (value, _) in chart.grid) {
      canvas.drawLine(Offset(0, y(value)), Offset(plot, y(value)), line);
    }
    for (final (value, text) in numbers) {
      text.paint(
        canvas,
        Offset(plot + AppSpace.tight, y(value) - text.height / 2),
      );
    }
    for (final (i, series) in chart.lines.indexed) {
      final color = series.color ?? colors.ink;
      drawTrace(
        canvas,
        runs[i],
        color,
        // With zero inside the scale, the ground stands on the zero line.
        bottom: chart.min < 0 && chart.max > 0 ? y(0) : bottom,
        area: chart.lines.length == 1 ? colors.area : null,
      );
      if (runs[i].isEmpty || series.history.samples.last.value.isNaN) continue;
      canvas.drawCircle(runs[i].last.last, 5, Paint()..color = color);
    }
    // Names stand between two lines, or outside them when those are close.
    final named = [
      for (final (i, series) in chart.lines.indexed)
        if (series.label != null && runs[i].isNotEmpty)
          (runs[i].last.last.dy, _text(series.label!, colors.muted)),
    ];
    final highest = named.map((n) => n.$1).fold(size.height, math.min);
    final lowest = named.map((n) => n.$1).fold(0.0, math.max);
    var first = true;
    for (final (at, name) in named) {
      final upper = lowest == highest ? first : at == highest;
      final between = lowest - highest > 2 * (name.height + AppSpace.item);
      first = false;
      final place = Offset(
        plot - name.width,
        upper == between ? at + 12 : at - 12 - name.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (place & name.size).inflate(3),
          const Radius.circular(4),
        ),
        Paint()..color = colors.well,
      );
      name.paint(canvas, place);
    }
    foot.paint(canvas, Offset(0, size.height - foot.height));
    now.paint(canvas, Offset(plot - now.width, size.height - now.height));
  }

  // The histories change in place, so any rebuild may bring new readings.
  @override
  bool shouldRepaint(_HistoryPainter old) => true;
}

class TileTrace extends StatelessWidget {
  const TileTrace({
    super.key,
    required this.history,
    required this.min,
    required this.max,
    required this.colors,
  });

  final History history;
  final double min, max;
  final InstrumentColors colors;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _TracePainter(this), size: Size.infinite);
}

double roomUnderWords(Size size) => math.max(
  math.min(
    size.height * .4 - 6,
    size.height - 12 - (size.width < 200 ? 80 : 64),
  ),
  0,
);

class _TracePainter extends CustomPainter {
  _TracePainter(this.trace);

  final TileTrace trace;

  @override
  void paint(Canvas canvas, Size size) {
    final room = roomUnderWords(size);
    double y(double value) =>
        size.height -
        AppSpace.tile -
        room *
            ((value.clamp(trace.min, trace.max) - trace.min) /
                (trace.max - trace.min));
    drawTrace(
      canvas,
      traceOf(trace.history, width: size.width, y: y),
      trace.colors.ink,
      bottom: size.height,
      area: trace.colors.area,
    );
  }

  @override
  bool shouldRepaint(_TracePainter old) => true;
}
