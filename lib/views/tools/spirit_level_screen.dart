import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';

class SpiritLevelScreen extends StatefulWidget {
  const SpiritLevelScreen({super.key});

  @override
  State<SpiritLevelScreen> createState() => _SpiritLevelScreenState();
}

/// Degrees after calibration.
typedef _Tilt = ({double pitch, double roll});

class _SpiritLevelScreenState extends State<SpiritLevelScreen> {
  SensorViewModel? _model;
  int _lastSample = 0;
  bool _hasReading = false, _isMissing = false, _wasLevel = false;

  /// Null before the first reading.
  final _tilt = ValueNotifier<_Tilt?>(null);
  static const _smoothing = .4;

  _Tilt _zero = (pitch: 0, roll: 0);
  bool _calibrated = false, _canReset = false;

  static const _info = [
    InfoText(
      'Lay the phone flat on the surface. Pitch is front to back. '
      'Roll is side to side.',
    ),
    InfoText('Tap Calibrate on a surface you know is level.'),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_model != null) return;
    _model = context.read<SensorViewModel>();
    _model!.addListener(_record);
    _record();
  }

  void _record() {
    final model = _model!;
    final available = model.isSensorAvailable('orientation');
    final missing = model.isSensorMissing('orientation');
    if (available != _hasReading || missing != _isMissing) {
      setState(() {
        _hasReading = available;
        _isMissing = missing;
      });
    }
    final version = model.sampleVersion('orientation');
    if (!available || version == _lastSample) return;
    _lastSample = version;
    final now = _reading();
    final old = _tilt.value ?? now;
    _tilt.value = (
      pitch: old.pitch + (now.pitch - old.pitch) * _smoothing,
      roll: old.roll + (now.roll - old.roll) * _smoothing,
    );
    // One short tap when it gets level, not while it stays level.
    final level = _isLevel(_tilt.value!);
    if (level && !_wasLevel) HapticFeedback.lightImpact();
    _wasLevel = level;
  }

  static bool _isLevel(_Tilt tilt) =>
      tiltOf(tilt.pitch, tilt.roll) < levelTolerance;

  _Tilt _reading() => (
    pitch: _model!.pitch * 180 / math.pi - _zero.pitch,
    roll: _model!.roll * 180 / math.pi - _zero.roll,
  );

  bool _calibrate() {
    _zero = (pitch: 0, roll: 0);
    _zero = _reading();
    _tilt.value = _reading();
    _wasLevel = true;
    setState(() => _calibrated = true);
    return true;
  }

  void _reset() {
    _zero = (pitch: 0, roll: 0);
    _tilt.value = _reading();
    setState(() => _calibrated = _canReset = false);
  }

  @override
  void dispose() {
    _model?.removeListener(_record);
    _tilt.dispose();
    super.dispose();
  }

  Widget _live(Widget Function(_Tilt? tilt) builder) => ValueListenableBuilder(
    valueListenable: _tilt,
    builder: (_, tilt, _) => builder(tilt),
  );

  @override
  Widget build(BuildContext context) {
    return SensorGate(
      tool: Tool.level,
      info: _info,
      sensor: 'motion sensor',
      available: _hasReading,
      missing: _isMissing,
      child: ToolScaffold(
        tool: Tool.level,
        info: _info,
        answer: _live(
          (tilt) => tilt == null
              ? const ToolAnswer.updating(widest: '8.8', unit: '°')
              : ToolAnswer(
                  value: formatNumber(tiltOf(tilt.pitch, tilt.roll)),
                  widest: '8.8',
                  unit: '°',
                  word: _isLevel(tilt) ? 'Level' : 'Not level',
                  good: _isLevel(tilt),
                ),
        ),
        round: true,
        panel: _live(
          (tilt) => LevelDial(
            tilt: tilt == null ? null : Offset(tilt.pitch, tilt.roll),
          ),
        ),
        caption: ToolCaption(_calibrated ? 'Calibrated' : ''),
        facts: _live(
          (tilt) => Facts([
            ('Pitch', tilt == null ? '–' : '${formatNumber(tilt.pitch)}°'),
            ('Roll', tilt == null ? '–' : '${formatNumber(tilt.roll)}°'),
          ], big: true),
        ),
        actions: [
          // Comes after "Calibrated", so nothing moves under the finger.
          if (_canReset)
            AppButton('Reset', kind: AppButtonKind.quiet, onPressed: _reset),
          ConfirmButton(
            'Calibrate',
            key: const ValueKey('calibrate'),
            onPressed: _hasReading ? _calibrate : null,
            onDone: () => setState(() => _canReset = _calibrated),
          ),
        ],
      ),
    );
  }
}

/// Every bubble goes to the high side, as in a real level.
class LevelDial extends StatelessWidget {
  const LevelDial({super.key, required this.tilt});

  /// Pitch and roll in degrees. Null before the first reading.
  final Offset? tilt;

  @override
  Widget build(BuildContext context) {
    final tilt = this.tilt, edge = AppLayout.of(context).edge;
    final less = AppMotion.less(context);
    final level = tilt != null && tilt.distance < levelTolerance;
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _GlassPainter(
            edge,
            AppFont.of(context),
            dialScaler(context),
          ),
        ),
        RepaintBoundary(
          child: WakeUp(
            ready: tilt != null,
            builder: (awake) => TweenAnimationBuilder<double>(
              tween: Tween(end: level ? 1 : 0),
              duration: level && !less ? AppMotion.small : Duration.zero,
              builder: (_, green, _) => tilt == null
                  ? CustomPaint(painter: _BubblePainter(null, 0, edge))
                  : TweenAnimationBuilder<Offset>(
                      tween: Tween(end: tilt),
                      duration: less ? Duration.zero : betweenReadings,
                      builder: (_, at, _) => CustomPaint(
                        painter: _BubblePainter(at * awake, green, edge),
                        size: Size.infinite,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The lower tube is for roll, the right one for pitch.
({Offset center, double radius, double tube, Rect right, Rect below}) _place(
  Size size,
  double edge,
) {
  const gap = 14.0;
  final tube = (size.width * .105).clamp(36.0, 56.0);
  final radius = [
    (size.width - 2 * edge - tube - gap) / 2,
    (size.height - tube - gap) / 2,
    280.0,
  ].reduce(math.min);
  final all = 2 * radius + gap + tube;
  final corner = Offset((size.width - all) / 2, (size.height - all) / 2);
  return (
    center: corner + Offset(radius, radius),
    radius: radius,
    tube: tube,
    right: corner + Offset(2 * radius + gap, 0) & Size(tube, 2 * radius),
    below: corner + Offset(0, 2 * radius + gap) & Size(2 * radius, tube),
  );
}

/// The rings are 5 and 10 degrees, the edge of the glass is 12.5.
class _GlassPainter extends CustomPainter {
  _GlassPainter(this.edge, this.font, this.scaler);

  final double edge;
  final TextStyle font;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.level.panelColors;
    final (:center, :radius, :tube, :right, :below) = _place(size, edge);
    final well = Paint()..color = colors.well;
    canvas
      ..drawRRect(RRect.fromRectXY(right, tube / 2, tube / 2), well)
      ..drawRRect(RRect.fromRectXY(below, tube / 2, tube / 2), well)
      ..translate(center.dx, center.dy)
      ..drawCircle(Offset.zero, radius, well)
      ..drawCircle(Offset.zero, radius * .8, Paint()..color = colors.dial)
      ..drawCircle(Offset.zero, radius * .4, well);
    for (var quarter = 0; quarter < 4; quarter++) {
      final way = Offset.fromDirection(quarter * math.pi / 2, radius);
      canvas.drawLine(way * .18, way * .8, strokePaint(colors.ghost, 1.5));
    }
    for (final (words, ring) in [('5°', .4), ('10°', .8)]) {
      final word = paintedText(words, colors.text, font: font, scaler: scaler);
      word.paint(canvas, Offset(8, radius * ring - 4 - word.height));
    }
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.edge != edge || old.scaler != scaler;
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.tilt, this.green, this.edge);

  final Offset? tilt;

  /// 1 when level.
  final double green;
  final double edge;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.level.panelColors, tilt = this.tilt;
    final (:center, :radius, :tube, :right, :below) = _place(size, edge);
    _drawTube(canvas, below.center, 0, below.size, tilt?.dy);
    _drawTube(canvas, right.center, math.pi / 2, below.size, tilt?.dx);

    canvas.translate(center.dx, center.dy);
    final color = Color.lerp(colors.text, colors.good, green)!;
    if (tilt != null) {
      final at = bubbleOffset(
        tilt.dx,
        tilt.dy,
        each: radius / 12.5,
        limit: radius * .84,
      );
      canvas
        ..drawCircle(at, radius * .145, Paint()..color = color)
        ..drawArc(
          Rect.fromCircle(center: at, radius: radius * .095),
          -160 * math.pi / 180,
          80 * math.pi / 180,
          false,
          strokePaint(colors.well.withValues(alpha: .55), 3)
            ..strokeCap = StrokeCap.round,
        );
    }
    canvas.drawCircle(
      Offset.zero,
      radius * .18,
      strokePaint(tilt == null ? colors.tick : color, 2 + 2 * green),
    );
  }

  void _drawTube(
    Canvas canvas,
    Offset center,
    double turn,
    Size size,
    double? degrees,
  ) {
    final colors = Tool.level.panelColors, tube = size.height;
    final level = degrees != null && degrees.abs() < levelTolerance;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(turn);
    if (degrees != null) {
      final end = size.width / 2 - tube;
      final at = (-degrees * size.width / 25).clamp(-end, end);
      canvas.drawRRect(
        RRect.fromRectXY(
          Rect.fromCenter(
            center: Offset(at, 0),
            width: tube * 1.6,
            height: tube * .62,
          ),
          tube * .31,
          tube * .31,
        ),
        Paint()..color = level ? colors.good : colors.text,
      );
    }
    final mark = strokePaint(level ? colors.good : colors.tick, 2);
    for (final x in [-tube * .95, tube * .95]) {
      canvas.drawLine(Offset(x, 5 - tube / 2), Offset(x, tube / 2 - 5), mark);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.tilt != tilt || old.green != green || old.edge != edge;
}
