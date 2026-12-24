import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import 'tool_parts.dart';

class AccelerometerScreen extends StatefulWidget {
  const AccelerometerScreen({super.key});

  @override
  State<AccelerometerScreen> createState() => _AccelerometerScreenState();
}

class _AccelerometerScreenState extends State<AccelerometerScreen> {
  double _peakAcceleration = 0.0; // m/s²
  double _peakDeceleration = 0.0; // m/s²
  double _topSpeed = 0.0; // km/h

  final _accelerationHistory = History(), _speedHistory = History();

  double _smoothedAccel = 0.0;
  static const double _smoothingFactor = 0.3;

  SensorViewModel? _model;
  int _lastAccelSample = 0, _lastSpeedSample = 0;

  static const double _noiseThreshold = 0.3; // m/s²

  bool _showSpeed = false;
  bool _hasReading = false, _isMissing = false;
  bool _hasSpeed = false, _isLoadingGps = false;

  /// Stays true while a new request runs, so the gate does not blink.
  bool _isOff = false;

  final _tick = ValueNotifier(0);

  static const _info = [
    InfoText(
      'Fix the phone flat, screen up, with its top in the direction of travel. '
      'Do not use it while you drive.',
    ),
    InfoText(
      'The motion sensor measures acceleration. Speed comes from GPS and needs '
      'open sky. Reset clears the peaks, the top speed and the charts.',
    ),
    OptionGroup(
      '0 to 100 km/h',
      children: [
        InfoTable([
          ('City car, 10 to 15 s', '2 to 3 m/s²'),
          ('Sports car, 3 to 5 s', '5 to 8 m/s²'),
          ('Supercar, under 3 s', 'Above 10 m/s²'),
        ]),
      ],
    ),
    OptionGroup(
      'Other examples',
      children: [
        InfoTable([
          ('Normal braking', '3 to 4 m/s²'),
          ('Emergency braking', '7 to 10 m/s²'),
          ('Train', '0.5 to 1.5 m/s²'),
          ('Elevator', '1 to 2 m/s²'),
        ]),
      ],
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_model != null) return;
    _model = context.read<SensorViewModel>();
    _model!.addListener(_updateMeasurements);
    _updateMeasurements();
  }

  @override
  void dispose() {
    _model?.removeListener(_updateMeasurements);
    _tick.dispose();
    super.dispose();
  }

  void _resetMeasurements() {
    _peakAcceleration = 0.0;
    _peakDeceleration = 0.0;
    _topSpeed = 0.0;
    _smoothedAccel = 0.0;
    _accelerationHistory.clear();
    _speedHistory.clear();
    _tick.value++;
  }

  void _updateMeasurements() {
    final model = _model!;
    final available = model.isSensorAvailable('linearAcceleration');
    final missing = model.isSensorMissing('linearAcceleration');
    final loading = model.isLoadingGPS;
    final speed = model.isSensorAvailable('gps') && model.gpsSpeedFresh;
    final off = !model.hasLocationPermission && (_isOff || !loading);
    if (available != _hasReading ||
        missing != _isMissing ||
        speed != _hasSpeed ||
        loading != _isLoadingGps ||
        off != _isOff) {
      setState(() {
        _hasReading = available;
        _isMissing = missing;
        _hasSpeed = speed;
        _isLoadingGps = loading;
        _isOff = off;
      });
    }
    final accelVersion = model.sampleVersion('linearAcceleration');
    final gpsVersion = model.sampleVersion('gps');
    final newAcceleration = available && accelVersion != _lastAccelSample;
    final newSpeed = model.gpsSpeedFresh && gpsVersion != _lastSpeedSample;
    if (!newAcceleration && !newSpeed) return;
    if (newAcceleration) {
      _lastAccelSample = accelVersion;
      final linearAccel = model.linearAccelY.abs() > _noiseThreshold
          ? model.linearAccelY
          : 0.0;
      _smoothedAccel =
          _smoothedAccel * (1 - _smoothingFactor) +
          linearAccel * _smoothingFactor;
      // Peaks use the window extremes: short bumps fall between updates.
      final yMax = model.linearAccelYMax, yMin = model.linearAccelYMin;
      _peakAcceleration = math.max(
        _peakAcceleration,
        yMax > _noiseThreshold ? yMax : 0.0,
      );
      _peakDeceleration = math.max(
        _peakDeceleration,
        -yMin > _noiseThreshold ? -yMin : 0.0,
      );
      _accelerationHistory.add(linearAccel);
    }
    if (newSpeed) {
      _lastSpeedSample = gpsVersion;
      _topSpeed = math.max(_topSpeed, model.gpsSpeedKmh);
      _speedHistory.add(model.gpsSpeedKmh);
    }
    _tick.value++;
  }

  Widget _live(Widget Function() builder) =>
      ListenableBuilder(listenable: _tick, builder: (_, _) => builder());

  Widget _answer() {
    if (_showSpeed) {
      return _hasSpeed
          ? ToolAnswer(
              value: formatNumber(_model!.gpsSpeedKmh),
              widest: '88.8',
              unit: 'km/h',
              word: '${formatNumber(_model!.gpsSpeed, 2)} m/s',
              detail: 'from GPS',
            )
          : GpsAnswer(
              _model!,
              widest: '88.8',
              unit: 'km/h',
              lacks: 'No speed yet',
            );
    }
    if (!_hasReading) {
      return const ToolAnswer.updating(widest: '8.88', unit: 'm/s²');
    }
    return ToolAnswer(
      value: formatNumber(_smoothedAccel, 2),
      widest: '8.88',
      unit: 'm/s²',
      word: _smoothedAccel.abs() > 0.5
          ? (_smoothedAccel > 0 ? 'Accelerating' : 'Braking')
          : 'Steady',
      tone: WordTone.strong,
    );
  }

  /// With braking the scale is as deep below zero as it is high above it.
  Widget _strip(
    History history, {
    required double least,
    required String unit,
  }) {
    final low = history.isEmpty ? 0.0 : math.min(history.min, 0.0);
    final scale = chartScale(
      0,
      history.isEmpty ? 0 : math.max(history.max, -low),
      least: least,
      unit: unit,
    );
    return HistoryStrip(
      history: history,
      min: low < 0 ? -scale.max : 0,
      max: scale.max,
      lines: [(scale.max, scale.grid.last.$2), if (low < 0) (0, '')],
      colors: Tool.acceleration.panelColors,
    );
  }

  Widget _gauge() => _showSpeed
      ? GaugeOverStrip(
          gauge: Gauge(
            colors: Tool.acceleration.panelColors,
            min: 0,
            max: 120,
            value: _hasSpeed ? _model!.gpsSpeedKmh : null,
            small: 10,
            ticks: [
              for (var speed = 0; speed <= 120; speed += 20)
                (speed.toDouble(), '$speed'),
            ],
          ),
          strip: _strip(_speedHistory, least: 15, unit: 'km/h'),
        )
      : GaugeOverStrip(
          gauge: Gauge(
            colors: Tool.acceleration.panelColors,
            min: -4,
            max: 4,
            zero: 0,
            value: _hasReading ? _smoothedAccel : null,
            small: .5,
            ticks: const [(-4, '−4'), (-2, '−2'), (0, '0'), (2, '2'), (4, '4')],
            ends: const ('Braking', 'Speeding up'),
          ),
          strip: _strip(_accelerationHistory, least: .1, unit: 'm/s²'),
        );

  @override
  Widget build(BuildContext context) {
    final model = _model!;
    final tabs = Padding(
      padding: const EdgeInsets.only(top: AppSpace.tile),
      child: SegmentedBar(
        segments: const [
          Segment(false, 'Acceleration'),
          Segment(true, 'Speed'),
        ],
        selected: _showSpeed,
        onChanged: (value) => setState(() => _showSpeed = value),
      ),
    );
    final noGps = _showSpeed && !_hasSpeed;
    return SensorGate(
      tool: Tool.acceleration,
      info: _info,
      sensor: 'motion sensor',
      available: _hasReading,
      missing: _isMissing,
      child: _showSpeed && _isOff
          ? LocationGate(
              tool: Tool.acceleration,
              info: _info,
              model: model,
              message: 'Speed comes from GPS.',
              caption: tabs,
            )
          : ToolScaffold(
              tool: Tool.acceleration,
              info: _info,
              answer: _live(_answer),
              panel: _live(_gauge),
              caption: tabs,
              facts: _live(
                () => Facts([
                  if (_showSpeed)
                    ('Top speed', '${formatNumber(_topSpeed)} km/h')
                  else ...[
                    (
                      'Peak acceleration',
                      '${formatNumber(_peakAcceleration, 2)} m/s²',
                    ),
                    (
                      'Peak braking',
                      '${formatNumber(_peakDeceleration, 2)} m/s²',
                    ),
                  ],
                ]),
              ),
              controls: [
                if (noGps && !_isLoadingGps) LocationSettingsRow(model),
              ],
              actions: [
                AppButton(
                  'Reset',
                  kind: AppButtonKind.quiet,
                  onPressed: _resetMeasurements,
                ),
                if (noGps)
                  AppButton(
                    'Try again',
                    onPressed: _isLoadingGps
                        ? null
                        : model.retryLocationPermission,
                  ),
              ],
            ),
    );
  }
}
