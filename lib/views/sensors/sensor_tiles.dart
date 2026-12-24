import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import '../tools/location_screen.dart' show drawHeading;
import '../tools/note.dart';
import 'live.dart';

class SensorTiles extends StatelessWidget {
  const SensorTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final (field, motion) = context.select(
      (SensorViewModel model) => (
        !model.isSensorMissing('magnetic'),
        !model.isSensorMissing('linearAcceleration'),
      ),
    );
    final large = hasLargeText(context);
    final layout = AppLayout.of(context);
    final height = large ? 0.0 : layout.tile;
    final gap = SizedBox.square(dimension: layout.tileGap);
    final microphone = _microphone(height), tuner = _tuner(height);
    final vibration = _vibration(height), location = _location(height);
    final altitude = _altitude(large ? 0 : 2 * height + layout.tileGap);
    Widget pair(Widget left, Widget right) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          gap,
          Expanded(child: right),
        ],
      ),
    );
    return Column(
      children: [
        for (final (i, tile) in [
          if (field) _magnetic(height),
          if (large) ...[
            microphone,
            altitude,
            tuner,
            if (motion) vibration,
            location,
          ] else ...[
            pair(
              Column(
                children: [
                  Expanded(child: microphone),
                  gap,
                  Expanded(child: tuner),
                ],
              ),
              altitude,
            ),
            motion ? pair(vibration, location) : location,
          ],
          if (motion) _acceleration(height),
          const _CheckRow(),
        ].indexed) ...[if (i > 0) gap, tile],
      ],
    );
  }

  /// The total field: "change" needs a baseline, and only the tool takes one.
  Widget _magnetic(double height) => Live(const ['magnetic'], (context, model) {
    final history = model.history('magnetic');
    // The usual field runs low in the tile, so a magnet has room to go up.
    final low = history.isEmpty ? 0.0 : history.min;
    final high = history.isEmpty ? 0.0 : history.max;
    return ToolTile(
      Tool.magnetic,
      minHeight: height,
      picture: TileTrace(
        history: history,
        min: low - 4,
        max: math.max(high, low + 26),
        colors: Tool.magnetic.tileColors,
      ),
      children: [
        if (model.isSensorAvailable('magnetic'))
          TileValue(formatNumber(model.magneticField), unit: 'µT total')
        else
          const TileStatus.updating(),
      ],
    );
  });

  Widget _microphone(double height) => Live(const ['sound'], (context, model) {
    final on = model.isSensorAvailable('sound');
    return ToolTile(
      Tool.microphone,
      minHeight: height,
      picture: CustomPaint(
        painter: _BarsPainter(on ? model.history('decibel') : null),
        size: Size.infinite,
      ),
      children: [
        if (on)
          TileValue(formatNumber(model.decibel), unit: 'dBFS')
        else if (model.isSoundOff)
          const TileStatus.off(Icons.mic_off)
        else
          const TileStatus.updating(),
      ],
    );
  });

  Widget _tuner(double height) => Live(const ['sound'], (context, model) {
    final on = model.isSensorAvailable('sound');
    final note = on && model.pitchFrequency > 0
        ? noteOf(model.pitchFrequency)
        : null;
    return ToolTile(
      Tool.tuner,
      minHeight: height,
      picture: CustomPaint(
        painter: _CentsPainter(on: on, cents: note?.cents),
        size: Size.infinite,
      ),
      children: [
        if (note != null)
          TileValue('${note.name}${note.octave}', unit: formatCents(note.cents))
        else if (on)
          const TileValue('No tone')
        else if (model.isSoundOff)
          const TileStatus.off(Icons.mic_off)
        else
          const TileStatus.updating(),
      ],
    );
  });

  Widget _location(double height) => Live(const ['gps'], (context, model) {
    final on = model.isSensorAvailable('gps');
    return ToolTile(
      Tool.location,
      minHeight: height,
      picture: CustomPaint(
        painter: _HeadingPainter(on: on, heading: model.gpsHeading),
        size: Size.infinite,
      ),
      children: [
        if (on) ...[
          for (final words in [
            formatLatitude(model.latitude),
            formatLongitude(model.longitude),
          ])
            Text(
              words,
              style: AppText.bodyStrong.copyWith(
                color: AppColors.onFill,
                height: AppSize.iconList / 16,
              ),
            ),
          if (model.altitude case final height?)
            TileLabel('${formatHeight(height)} high'),
        ] else if (model.isLocationOff)
          const TileStatus.off(Icons.location_off)
        else
          const TileStatus.updating(),
      ],
    );
  });

  Widget _altitude(double height) => Live(const ['gps'], (context, model) {
    final on = model.isSensorAvailable('gps');
    return ToolTile(
      Tool.altitude,
      minHeight: height,
      picture: CustomPaint(
        painter: _TapePainter(
          on ? model.altitude : null,
          AppFont.of(context),
          MediaQuery.textScalerOf(context),
        ),
        size: Size.infinite,
      ),
      children: [
        if (on)
          TileValue(switch (model.altitude) {
            final height? => formatNumber(height),
            null => '–',
          }, unit: 'm')
        else if (model.isLocationOff)
          const TileStatus.off(Icons.location_off)
        else
          const TileStatus.updating(),
      ],
    );
  });

  Widget _vibration(double height) => Live(const ['linearAcceleration'], (
    context,
    model,
  ) {
    final history = model.history('linearAcceleration');
    return ToolTile(
      Tool.vibration,
      minHeight: height,
      picture: TileTrace(
        history: history,
        min: 0,
        max: math.max(3.2, history.isEmpty ? 0 : history.max),
        colors: Tool.vibration.tileColors,
      ),
      children: [
        if (model.isSensorAvailable('linearAcceleration'))
          TileValue(formatNumber(model.linearAccelMagnitude, 2), unit: 'm/s²')
        else
          const TileStatus.updating(),
      ],
    );
  });

  Widget _acceleration(double height) =>
      Live(const ['linearAcceleration', 'gps'], (context, model) {
        final on = model.isSensorAvailable('linearAcceleration');
        final speed = TileLabel(
          model.isLocationOff
              ? 'Speed off'
              : model.gpsSpeedFresh
              ? '${formatNumber(model.gpsSpeedKmh)} km/h'
              : '– km/h',
        );
        // The ruler shows the direction. Large text leaves no room for it.
        final shown = hasLargeText(context)
            ? model.linearAccelY
            : model.linearAccelY.abs();
        final value = on
            ? TileValue(formatNumber(shown, 2), unit: 'm/s²')
            : const TileStatus.updating();
        return ToolTile(
          Tool.acceleration,
          minHeight: height,
          picture: on ? AccelerationRuler(value: model.linearAccelY) : null,
          children: hasLargeText(context)
              ? [value, speed]
              : [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(child: value),
                      speed,
                    ],
                  ),
                ],
        );
      });
}

class _CheckRow extends StatelessWidget {
  const _CheckRow();

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final (worksOf, works, off, all) = context.select(
      (SensorViewModel model) => (
        model.worksOf,
        model.countOf(SensorState.works),
        model.countOf(SensorState.off),
        model.countOf(SensorState.off) + model.countOf(SensorState.waiting) ==
            0,
      ),
    );
    return ToolTileFrame(
      tool: Tool.check,
      // On a tablet Concert mode stands beside it.
      minHeight: layout.wide ? layout.slim : AppSize.touch,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.tile,
          vertical: AppSpace.hair,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          runAlignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.tile,
          runSpacing: AppSpace.hair,
          children: [
            const ToolName(Tool.check, color: AppColors.onFill),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: TileLabel(
                    works == 0
                        ? 'Updating'
                        : off == 0
                        ? '$worksOf work'
                        : '$worksOf work, $off off',
                  ),
                ),
                if (works > 0 && all)
                  const Padding(
                    padding: EdgeInsets.only(left: AppSpace.tight),
                    child: Icon(
                      Icons.check,
                      size: AppSpace.item,
                      color: AppColors.goodOnFill,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CentsPainter extends CustomPainter {
  _CentsPainter({required this.on, required this.cents});

  final bool on;

  /// Null while there is no tone.
  final double? cents;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.tuner.tileColors, cents = this.cents;
    final y = size.height - AppSpace.tile;
    final each = (size.width - 2 * AppSpace.tile) / 100;
    double x(num cents) => size.width / 2 + each * cents;
    if (on) {
      canvas.drawRRect(
        RRect.fromLTRBR(x(-5), y - 22, x(5), y, const Radius.circular(2)),
        Paint()..color = AppColors.goodZone,
      );
    }
    for (var mark = -50; mark <= 50; mark += 10) {
      canvas.drawLine(
        Offset(x(mark), y),
        Offset(x(mark), y - (mark % 50 == 0 ? 12 : 6)),
        strokePaint(on ? colors.tick : colors.ghost, 1.5),
      );
    }
    if (cents == null) return;
    canvas.drawLine(
      Offset(x(cents), y - 2),
      Offset(x(cents), y - 22),
      strokePaint(colors.ink, 4)..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CentsPainter old) => old.on != on || old.cents != cents;
}

class _HeadingPainter extends CustomPainter {
  _HeadingPainter({required this.on, required this.heading});

  final bool on;

  /// Null while the phone stands still.
  final double? heading;

  @override
  void paint(Canvas canvas, Size size) {
    // In a low tile it would stand behind "Tap to turn on".
    if (!on) return;
    final colors = Tool.location.tileColors, heading = this.heading;
    final ink = Paint()..color = colors.ink;
    canvas
      // In a low tile it stands beside the latitude, the shorter of the two.
      ..translate(size.width - 28, size.height < 130 ? 44 : size.height - 28)
      ..drawCircle(Offset.zero, 15.25, strokePaint(colors.tick, 1.5));
    heading == null
        ? canvas.drawCircle(Offset.zero, 4, ink)
        : drawHeading(canvas, heading, .5, ink);
  }

  @override
  bool shouldRepaint(_HeadingPainter old) =>
      old.on != on || old.heading != heading;
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.history);

  /// Null while the microphone is off.
  final History? history;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.microphone.tileColors;
    const each = 6.0, bar = 3.0, quietest = -60.0;
    final count = (size.width - 2 * AppSpace.tile + each - bar) ~/ each;
    final room = math.max(roomUnderWords(size), bar);
    final part = History.window.inMilliseconds / count;
    // Parts stand on the clock, so a bar keeps its height while it moves.
    int partOf(DateTime time) => time.millisecondsSinceEpoch ~/ part;
    final loudest = <int, double>{};
    for (final sample in history?.samples ?? const []) {
      loudest.update(
        partOf(sample.time),
        (value) => math.max(value, sample.value),
        ifAbsent: () => sample.value,
      );
    }
    final last = loudest.keys.fold(0, math.max);
    for (var i = 0; i < count; i++) {
      final level = loudest[last - (count - 1 - i)];
      final height = level == null
          ? bar
          : math.max(bar, room * (1 - level.clamp(quietest, 0) / quietest));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            AppSpace.tile + i * each,
            size.height - AppSpace.tile - height,
            bar,
            height,
          ),
          const Radius.circular(bar / 2),
        ),
        Paint()..color = level == null ? colors.ghost : colors.ink,
      );
    }
  }

  // The history changes in place, so any rebuild may bring new readings.
  @override
  bool shouldRepaint(_BarsPainter old) => true;
}

class _TapePainter extends CustomPainter {
  _TapePainter(this.altitude, this.font, this.scaler);

  /// In meters. Null without a reading.
  final double? altitude;
  final TextStyle font;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.altitude.tileColors;
    final value = altitude ?? 0;
    final x = size.width - 42, meter = size.height / 20;
    // It starts under the name.
    const top = 56.0;
    final middle = (top + size.height) / 2;
    for (var height = (value - 11).ceil(); height <= value + 11; height++) {
      final y = middle - (height - value) * meter;
      if (y < top || y > size.height) continue;
      final numbered = height % 5 == 0;
      canvas.drawLine(
        Offset(x, y),
        Offset(x - (numbered ? 14 : 8), y),
        strokePaint(altitude == null ? colors.ghost : colors.tick, 1.5),
      );
      if (altitude == null || !numbered || y > size.height - AppSpace.item) {
        continue;
      }
      final number = paintedText(
        formatNumber(height.toDouble(), 0),
        colors.muted,
        font: font,
        scaler: scaler,
      );
      number.paint(canvas, Offset(x + AppSpace.tight, y - number.height / 2));
    }
    if (altitude == null) return;
    canvas.drawLine(
      Offset(x, middle),
      Offset(x - 40, middle),
      strokePaint(colors.ink, 4)..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TapePainter old) =>
      old.altitude != altitude || old.scaler != scaler;
}
