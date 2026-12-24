import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/history.dart';
import 'history_chart.dart';
import 'instruments.dart';

/// A pause or [History.none] starts a new line. Without [now] the lines end at
/// the newest reading, so a paused strip keeps still.
List<List<Offset>> traceOf(
  History history, {
  required double width,
  required double Function(double value) y,
  Duration window = History.window,
  DateTime? now,
}) {
  const pause = Duration(seconds: 5);
  final runs = <List<Offset>>[];
  if (history.samples.isEmpty) return runs;
  final end = now ?? history.samples.last.time;
  DateTime? last;
  for (final (:time, :value) in history.samples) {
    final age = end.difference(time);
    if (age > window) continue;
    if (value.isNaN) {
      last = null;
      continue;
    }
    if (last == null || time.difference(last) > pause) runs.add([]);
    last = time;
    runs.last.add(
      Offset(
        width * (1 - age.inMilliseconds / window.inMilliseconds),
        y(value),
      ),
    );
  }
  return runs;
}

void drawTrace(
  Canvas canvas,
  List<List<Offset>> runs,
  Color color, {
  Color? area,
  double bottom = 0,
}) {
  for (final points in runs.where((run) => run.length > 1)) {
    if (area != null) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(points.first.dx, bottom),
          ...points,
          Offset(points.last.dx, bottom),
        ], true),
        Paint()..color = area,
      );
    }
    canvas.drawPath(
      Path()..addPolygon(points, false),
      strokePaint(color, 2.5)
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }
}

/// The highest reading of each [every], the newest first, null without one.
List<double?> peaksOf(
  History history, {
  required Duration every,
  required int count,
}) {
  final peaks = List<double?>.filled(count, null);
  if (history.samples.isEmpty) return peaks;
  int slotOf(DateTime time) =>
      time.millisecondsSinceEpoch ~/ every.inMilliseconds;
  final now = slotOf(history.samples.last.time);
  for (final (:time, :value) in history.samples) {
    final slot = now - slotOf(time);
    if (slot >= count || value.isNaN) continue;
    peaks[slot] = math.max(peaks[slot] ?? value, value);
  }
  return peaks;
}

class HistoryStrip extends StatelessWidget {
  const HistoryStrip({
    super.key,
    required this.history,
    required this.min,
    required this.max,
    required this.lines,
    required this.colors,
  });

  final History history;
  final double min, max;

  /// Empty words draw the line only.
  final List<(double, String)> lines;
  final InstrumentColors colors;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _StripPainter(
      this,
      AppLayout.of(context).edge,
      AppFont.of(context),
      MediaQuery.textScalerOf(context),
    ),
    size: Size.infinite,
  );
}

class _StripPainter extends CustomPainter {
  _StripPainter(this.strip, this.edge, this.font, this.scaler)
    : _newest = strip.history.samples.lastOrNull;

  final HistoryStrip strip;
  final double edge;
  final TextStyle font;
  final TextScaler scaler;

  /// The history changes in place; a new last reading says that it did.
  final ({DateTime time, double value})? _newest;

  @override
  void paint(Canvas canvas, Size size) {
    final HistoryStrip(:history, :min, :max, :lines, :colors) = strip;
    TextPainter text(String words) => paintedText(
      words,
      colors.text,
      // The line may pass behind the words.
      font: font.copyWith(shadows: [Shadow(color: colors.page, blurRadius: 4)]),
      scaler: scaler,
    );
    final old = text('60 s ago'), now = text('Now');
    final bottom = size.height - old.height - 6;
    // Room above for the words of the highest line.
    final top = lines.any((line) => line.$1 == max) ? old.height + 16 : 22.0;
    double y(double value) =>
        bottom - (bottom - top) * ((value.clamp(min, max) - min) / (max - min));

    final end = size.width - edge;
    final runs = traceOf(history, width: end, y: y);
    drawTrace(
      canvas,
      runs,
      colors.ink,
      area: colors.area,
      bottom: y(min < 0 ? 0 : min),
    );
    for (final (value, words) in lines) {
      canvas.drawLine(
        Offset(0, y(value)),
        Offset(size.width, y(value)),
        strokePaint(colors.line, 1),
      );
      if (words.isEmpty) continue;
      final word = text(words);
      word.paint(canvas, Offset(edge, y(value) - word.height - 2));
    }
    if (runs.isNotEmpty && !_newest!.value.isNaN) {
      canvas.drawCircle(runs.last.last, 5, Paint()..color = colors.text);
    }
    old.paint(canvas, Offset(edge, size.height - old.height));
    now.paint(canvas, Offset(end - now.width, size.height - now.height));
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old._newest != _newest ||
      old.strip.min != strip.min ||
      old.strip.max != strip.max ||
      !listEquals(old.strip.lines, strip.lines) ||
      old.edge != edge ||
      old.scaler != scaler;
}
