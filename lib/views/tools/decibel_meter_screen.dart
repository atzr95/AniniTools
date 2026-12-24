import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import 'tool_parts.dart';

/// Digital level only: physical sound pressure needs calibration.
class DecibelMeterScreen extends StatefulWidget {
  const DecibelMeterScreen({super.key});
  @override
  State<DecibelMeterScreen> createState() => _DecibelMeterScreenState();
}

class _DecibelMeterScreenState extends State<DecibelMeterScreen> {
  SensorViewModel? _model;
  int _lastSample = 0, _sampleCount = 0;
  double _averageDb = 0;
  final _history = History();

  /// Stays true while a new request runs, so the gate does not blink.
  bool _isOff = false;
  bool _hasReading = false, _isAsking = false;

  final _tick = ValueNotifier(0);

  static const _info = [
    InfoText(
      'This is the strength of the microphone signal in dBFS. 0 is the highest '
      'it can record.',
    ),
    InfoText(
      'It is not sound pressure. Do not use it to judge if a sound is safe for '
      'your hearing.',
    ),
    InfoText(
      'Average counts from the last Reset. Recent peak is the highest '
      'level in the chart.',
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_model != null) return;
    _model = context.read<SensorViewModel>();
    _model!.addListener(_recordReading);
    _recordReading();
  }

  void _recordReading() {
    final model = _model!;
    final available = model.isSensorAvailable('sound');
    final asking = model.isRequestingSound;
    final off = !available && (_isOff || !asking);
    if (available != _hasReading || asking != _isAsking || off != _isOff) {
      setState(() {
        _hasReading = available;
        _isAsking = asking;
        _isOff = off;
      });
    }
    final version = model.sampleVersion('sound');
    if (!available || version == _lastSample) return;
    _lastSample = version;
    _sampleCount++;
    _averageDb += (model.decibel - _averageDb) / _sampleCount;
    _history.add(model.decibel);
    _tick.value++;
  }

  void _reset() {
    _history.clear();
    _sampleCount = 0;
    _averageDb = 0;
    _tick.value++;
  }

  @override
  void dispose() {
    _model?.removeListener(_recordReading);
    _tick.dispose();
    super.dispose();
  }

  Widget _live(Widget Function() builder) =>
      ListenableBuilder(listenable: _tick, builder: (_, _) => builder());

  Widget _answer() {
    if (!_hasReading) {
      return const ToolAnswer.updating(widest: '−88.8', unit: 'dBFS');
    }
    final level = _model!.decibel, hertz = _model!.pitchFrequency;
    return ToolAnswer(
      // Complete silence is −160; a decimal would push the unit off the screen.
      value: formatNumber(level, level > -100 ? 1 : 0),
      widest: '−88.8',
      unit: 'dBFS',
      word: hertz > 0
          ? 'Pitch ${_model!.pitchNote}, ${hertz.round()} Hz'
          : 'No clear pitch',
    );
  }

  @override
  Widget build(BuildContext context) => MicrophoneGate(
    tool: Tool.microphone,
    info: _info,
    model: _model!,
    off: _isOff,
    available: _hasReading,
    child: ToolScaffold(
      tool: Tool.microphone,
      info: _info,
      answer: _live(_answer),
      panel: _live(() => LevelBars(history: _history)),
      facts: _live(
        () => Facts([
          (
            'Average',
            _sampleCount == 0 ? '–' : '${formatNumber(_averageDb)} dBFS',
          ),
          (
            'Recent peak',
            _history.isEmpty ? '–' : '${formatNumber(_history.max)} dBFS',
          ),
        ]),
      ),
      actions: [
        AppButton('Reset', kind: AppButtonKind.quiet, onPressed: _reset),
      ],
    ),
  );
}

class LevelBars extends StatelessWidget {
  const LevelBars({super.key, required this.history});

  final History history;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: WakeUp(
      ready: !history.isEmpty,
      builder: (awake) => CustomPaint(
        painter: _LevelPainter(
          history,
          awake,
          AppLayout.of(context).edge,
          AppFont.of(context),
          MediaQuery.textScalerOf(context),
        ),
        size: Size.infinite,
      ),
    ),
  );
}

class _LevelPainter extends CustomPainter {
  _LevelPainter(this.history, this.awake, this.edge, this.font, this.scaler)
    : _newest = history.samples.lastOrNull;

  final History history;
  final double awake, edge;
  final TextStyle font;
  final TextScaler scaler;

  /// The history changes in place; a new last reading says that it did.
  final ({DateTime time, double value})? _newest;

  static const _each = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.microphone.panelColors;
    TextPainter text(String words) =>
        paintedText(words, colors.text, font: font, scaler: scaler);
    final old = text('60 s ago'), now = text('Now'), unit = text('dBFS');
    final bottom = size.height - old.height - 10, middle = bottom / 2;
    double room(double level) =>
        (middle - 4) * ((level + 60) / 60).clamp(0.0, 1.0);
    final left = edge + math.max(44, unit.width + AppSpace.tile);

    for (final (level, words) in [(0.0, '0'), (-20.0, '−20'), (-40.0, '−40')]) {
      final y = middle - room(level), word = text(words);
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width, y),
        strokePaint(colors.line, 1),
      );
      word.paint(canvas, Offset(edge, math.max(y - word.height / 2, 0)));
    }
    unit.paint(canvas, Offset(edge, middle - unit.height / 2));

    void bar(int i, double level, double width, Color color) {
      final half = math.max(1.0, room(level) * awake);
      canvas.drawRRect(
        RRect.fromRectXY(
          Rect.fromCenter(
            center: Offset(left + (i + .5) * _each, middle),
            width: width,
            height: 2 * half,
          ),
          width / 2,
          width / 2,
        ),
        Paint()..color = color,
      );
    }

    final count = math.max((size.width - edge - left) ~/ _each, 2);
    final peaks = peaksOf(
      history,
      every: History.window ~/ (count - 1),
      count: count - 1,
    );
    for (final (age, peak) in peaks.indexed) {
      if (peak == null) continue;
      final i = count - 2 - age;
      bar(i, peak, 4, colors.ink.withValues(alpha: .35 + .6 * i / count));
    }
    if (_newest != null) bar(count - 1, _newest.value, 6, colors.text);

    old.paint(canvas, Offset(left, size.height - old.height));
    now.paint(
      canvas,
      Offset(size.width - edge - now.width, size.height - now.height),
    );
  }

  @override
  bool shouldRepaint(_LevelPainter old) =>
      old._newest != _newest ||
      old.awake != awake ||
      old.edge != edge ||
      old.scaler != scaler;
}
