import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import 'tool_parts.dart';

class VibrationAnalyzerScreen extends StatefulWidget {
  const VibrationAnalyzerScreen({super.key});

  @override
  State<VibrationAnalyzerScreen> createState() =>
      _VibrationAnalyzerScreenState();
}

enum _View { rings, history, frequency }

class _VibrationAnalyzerScreenState extends State<VibrationAnalyzerScreen> {
  double _peakVibration = 0.0;
  double _averageVibration = 0.0;
  int _sampleCount = 0;

  /// The reading of each update, and the strongest one since the last update.
  final _history = History(), _shakes = History();

  // Counts the readings from each of these Hz up to the next one.
  static const _frequencyStarts = [0, 5, 20, 50, 100];
  final _frequencyCounts = List.filled(_frequencyStarts.length, 0);

  SensorViewModel? _model;
  int _lastSample = 0;
  bool _hasReading = false, _isMissing = false;
  _View _view = _View.rings;

  final _tick = ValueNotifier(0);

  static const _info = [
    InfoText(
      'Put the phone flat and firmly on the machine, without a case. Start '
      'before the machine does and measure for 10 to 30 seconds.',
    ),
    InfoText(
      'Compare with a normal day and look for sudden changes. The frequency is '
      'an estimate from the strength.',
    ),
    OptionGroup(
      'Strength in m/s²',
      children: [
        InfoTable([
          ('Still, under 0.5', 'Normal'),
          ('Light, 0.5 to 1.5', 'Runs smoothly'),
          ('Moderate, 1.5 to 3', 'Heavy machine'),
          ('Strong, 3 to 5', 'Worn or unbalanced'),
          ('Very strong, above 5', 'Check the machine'),
        ]),
      ],
    ),
    OptionGroup(
      'What is normal, in m/s²',
      children: [
        InfoTable([
          ('Home appliance', 'Under 1'),
          ('Car engine, idle', '0.5 to 2'),
          ('Car engine, revving', '2 to 5'),
          ('Washing machine, balanced', '1 to 3'),
        ]),
      ],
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

  @override
  void dispose() {
    _model?.removeListener(_recordReading);
    _tick.dispose();
    super.dispose();
  }

  void _recordReading() {
    final model = _model!;
    final available = model.isSensorAvailable('linearAcceleration');
    final missing = model.isSensorMissing('linearAcceleration');
    if (available != _hasReading || missing != _isMissing) {
      setState(() {
        _hasReading = available;
        _isMissing = missing;
      });
    }
    final version = model.sampleVersion('linearAcceleration');
    if (!available || version == _lastSample) return;
    _lastSample = version;
    final vibration = model.linearAccelMagnitude;
    // Above [vibration] when a short bump fell between two updates.
    _peakVibration = math.max(_peakVibration, model.linearAccelPeakMagnitude);
    _shakes.add(model.linearAccelPeakMagnitude);
    _sampleCount++;
    _averageVibration =
        (_averageVibration * (_sampleCount - 1) + vibration) / _sampleCount;
    _history.add(vibration);
    final frequency = _estimateFrequency(vibration);
    _frequencyCounts[_frequencyStarts.lastIndexWhere(
      (start) => start <= frequency,
    )]++;
    _tick.value++;
  }

  void _resetMeasurements() {
    _peakVibration = 0.0;
    _averageVibration = 0.0;
    _sampleCount = 0;
    _history.clear();
    _shakes.clear();
    _frequencyCounts.fillRange(0, _frequencyCounts.length, 0);
    _tick.value++;
  }

  // ponytail: rough guess from the strength, no FFT: samples come too slowly.
  // Upgrade path: buffer raw samples and run an FFT if accuracy matters.
  double _estimateFrequency(double vibration) {
    if (vibration < 0.1) return 0;
    if (vibration < 0.5) return 5.0;
    if (vibration < 1.0) return 15.0;
    if (vibration < 2.0) return 30.0;
    if (vibration < 4.0) return 60.0;
    return 90.0;
  }

  String _getVibrationLevel(double vibration) {
    if (vibration < 0.5) {
      return 'Still';
    } else if (vibration < 1.5) {
      return 'Light';
    } else if (vibration < 3.0) {
      return 'Moderate';
    } else if (vibration < 5.0) {
      return 'Strong';
    } else {
      return 'Very strong';
    }
  }

  Widget _live(Widget Function() builder) =>
      ListenableBuilder(listenable: _tick, builder: (_, _) => builder());

  Widget _answer() {
    if (!_hasReading) {
      return const ToolAnswer.updating(widest: '8.88', unit: 'm/s²');
    }
    final vibration = _model!.linearAccelMagnitude;
    return ToolAnswer(
      value: formatNumber(vibration, 2),
      widest: '8.88',
      unit: 'm/s²',
      word: _getVibrationLevel(vibration),
      tone: WordTone.strong,
    );
  }

  Widget _picture(double awake) {
    switch (_view) {
      case _View.rings:
        return ShakeRings(
          history: _shakes,
          // The picture of the phone goes to the other side with each reading.
          shift: _hasReading
              ? math.min(_model!.linearAccelMagnitude, 4) *
                    (_sampleCount.isEven ? 1.6 : -1.6)
              : 0,
          awake: awake,
        );
      case _View.history:
        final scale = chartScale(
          0,
          _history.isEmpty ? 0 : _history.max,
          least: .1,
          unit: 'm/s²',
        );
        final [_, low, middle, (high, words), _] = scale.grid;
        return HistoryStrip(
          history: _history,
          min: 0,
          max: scale.max,
          lines: [low, middle, (high, '$words m/s²')],
          colors: Tool.vibration.panelColors,
        );
      case _View.frequency:
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: AppLayout.of(context).edge),
          child: FrequencyBars(
            starts: _frequencyStarts,
            shares: [
              for (final count in _frequencyCounts)
                _sampleCount == 0 ? 0 : count / _sampleCount,
            ],
          ),
        );
    }
  }

  Widget _facts() {
    final hertz = _hasReading
        ? _estimateFrequency(_model!.linearAccelMagnitude).round()
        : 0;
    final none = _sampleCount == 0;
    return Facts([
      ('Average', none ? '–' : '${formatNumber(_averageVibration, 2)} m/s²'),
      ('Peak', none ? '–' : '${formatNumber(_peakVibration, 2)} m/s²'),
      ('Frequency', hertz == 0 ? '–' : 'About $hertz Hz'),
    ]);
  }

  @override
  Widget build(BuildContext context) => SensorGate(
    tool: Tool.vibration,
    info: _info,
    sensor: 'motion sensor',
    available: _hasReading,
    missing: _isMissing,
    child: ToolScaffold(
      tool: Tool.vibration,
      info: _info,
      answer: _live(_answer),
      panel: RepaintBoundary(
        child: _live(() => WakeUp(ready: !_shakes.isEmpty, builder: _picture)),
      ),
      caption: Padding(
        padding: const EdgeInsets.only(top: AppSpace.tile),
        child: SegmentedBar(
          segments: const [
            Segment(_View.rings, 'Rings'),
            Segment(_View.history, 'History'),
            Segment(_View.frequency, 'Frequency'),
          ],
          selected: _view,
          onChanged: (value) => setState(() => _view = value),
        ),
      ),
      facts: _live(_facts),
      actions: [
        AppButton(
          'Reset',
          kind: AppButtonKind.quiet,
          onPressed: _resetMeasurements,
        ),
      ],
    ),
  );
}

class ShakeRings extends StatelessWidget {
  const ShakeRings({
    super.key,
    required this.history,
    required this.shift,
    required this.awake,
  });

  final History history;

  /// How far the phone in the middle stands from its place.
  final double shift;

  /// From [WakeUp].
  final double awake;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RingsPainter(
      history,
      AppMotion.less(context) ? 0 : shift,
      awake,
      AppLayout.of(context).edge,
      AppFont.of(context),
      MediaQuery.textScalerOf(context),
    ),
    size: Size.infinite,
  );
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(
    this.history,
    this.shift,
    this.awake,
    this.edge,
    this.font,
    this.scaler,
  ) : _newest = history.samples.lastOrNull;

  final History history;
  final double shift, awake, edge;
  final TextStyle font;
  final TextScaler scaler;

  /// The history changes in place; a new last reading says that it did.
  final ({DateTime time, double value})? _newest;

  static const _count = 10;
  static const _time = Duration(seconds: 3);

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.vibration.panelColors;
    final words =
        paintedText(
            'One ring is 3 seconds. Thick is strong.',
            colors.text,
            font: font,
            scaler: scaler,
          )
          ..textAlign = TextAlign.center
          ..layout(
            minWidth: size.width - 2 * edge,
            maxWidth: size.width - 2 * edge,
          );
    words.paint(canvas, Offset(edge, size.height - words.height));

    final height = size.height - words.height - 8;
    final radius = [
      size.width / 2 - edge + 8,
      height / 2 - 2,
      300.0,
    ].reduce(math.min);
    final middle = radius * .24, step = (radius - middle) / (_count + .5);
    canvas.translate(size.width / 2, height / 2);

    // The rings move out as time goes, one step in three seconds.
    final passed = _newest == null
        ? 0.0
        : _newest.time.millisecondsSinceEpoch %
              _time.inMilliseconds /
              _time.inMilliseconds;
    final shakes = peaksOf(history, every: _time, count: _count + 1).skip(1);
    for (final (i, shake) in shakes.indexed) {
      final at = middle + (i + passed + .5) * step;
      if (shake == null || at > radius - step / 2) continue;
      final strong = math.pow(((shake - .4) / 2.6).clamp(0.0, 1.0), 1.6);
      final width = 1.5 + (step - 3) * strong;
      canvas.drawCircle(
        Offset.zero,
        at,
        strokePaint(colors.ink, width * awake),
      );
    }

    canvas
      ..drawCircle(Offset.zero, middle - 4, Paint()..color = colors.text)
      ..translate(shift, 0)
      ..rotate(shift * 1.5 * math.pi / 180);
    final phone = middle * .5;
    canvas
      ..drawRRect(
        RRect.fromRectXY(
          Rect.fromCenter(
            center: Offset.zero,
            width: phone * 1.16,
            height: phone * 2,
          ),
          phone * .22,
          phone * .22,
        ),
        Paint()..color = colors.page,
      )
      ..drawRect(
        Rect.fromLTWH(-phone * .4, -phone * .72, phone * .8, phone * 1.3),
        Paint()..color = colors.text,
      );
  }

  @override
  bool shouldRepaint(_RingsPainter old) =>
      old._newest != _newest ||
      old.shift != shift ||
      old.awake != awake ||
      old.edge != edge ||
      old.scaler != scaler;
}

/// One bar from each of [starts], in Hz, to the next. [shares] are 0 to 1.
class FrequencyBars extends StatelessWidget {
  const FrequencyBars({super.key, required this.starts, required this.shares});

  final List<int> starts;
  final List<double> shares;

  String _percent(int i) => '${(shares[i] * 100).round()} %';

  @override
  Widget build(BuildContext context) => Semantics(
    label: [
      for (var i = 0; i < starts.length; i++)
        i == starts.length - 1
            ? 'Above ${starts[i]} hertz ${_percent(i)}'
            : '${starts[i]} to ${starts[i + 1]} hertz ${_percent(i)}',
    ].join(', '),
    child: CustomPaint(
      painter: _BarsPainter(
        this,
        AppFont.of(context),
        MediaQuery.textScalerOf(context),
      ),
      size: Size.infinite,
    ),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.bars, this.font, this.scaler);

  final FrequencyBars bars;
  final TextStyle font;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.vibration.panelColors;
    TextPainter text(String words, Color color) =>
        paintedText(words, color, font: font, scaler: scaler);
    final count = bars.starts.length, each = size.width / count;
    final highest = bars.shares.reduce(math.max);
    final line = text('0', colors.muted).height;
    final bottom = size.height - line - AppSpace.tight;
    final room = bottom - line - AppSpace.tight;
    for (var i = 0; i < count; i++) {
      final share = bars.shares[i], best = share > 0 && share == highest;
      final top = bottom - room * share;
      if (share > 0) {
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            i * each + 2,
            top,
            (i + 1) * each - 2,
            bottom,
            topLeft: const Radius.circular(AppSpace.hair),
            topRight: const Radius.circular(AppSpace.hair),
          ),
          Paint()..color = best ? colors.ink : colors.tick,
        );
      }
      final percent = text(bars._percent(i), best ? colors.text : colors.muted);
      percent.paint(
        canvas,
        Offset((i + .5) * each - percent.width / 2, top - line - 4),
      );
      // The numbers stand under the edges between two bars.
      final hertz = text(
        i == count - 1 ? '${bars.starts[i]} Hz' : '${bars.starts[i]}',
        colors.muted,
      );
      hertz.paint(
        canvas,
        Offset(
          i == 0 ? 0 : i * each - hertz.width / 2,
          size.height - hertz.height,
        ),
      );
    }
    canvas.drawLine(
      Offset(0, bottom),
      Offset(size.width, bottom),
      strokePaint(colors.line, 1),
    );
  }

  @override
  bool shouldRepaint(_BarsPainter old) => true;
}
