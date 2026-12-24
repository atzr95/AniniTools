import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import 'tool_parts.dart';

class MetalDetectorScreen extends StatefulWidget {
  const MetalDetectorScreen({super.key});

  @override
  State<MetalDetectorScreen> createState() => _MetalDetectorScreenState();
}

class _MetalDetectorScreenState extends State<MetalDetectorScreen> {
  double _baselineMagnitude = 0.0;
  bool _isCalibrated = false;
  double _sensitivity = 50.0; // Detection range: 10 (more sensitive) to 200.
  bool _audioEnabled = true;

  double _maxRecorded = 0.0;
  final _history = History();

  Timer? _beepTimer;
  final AudioPlayer _audioPlayer = AudioPlayer();

  double _smoothedMagnitude = 0.0;
  // Strong smoothing, against false signals from hand movement.
  static const double _smoothingFactor = 0.15;
  final List<double> _calibrationSamples = [];

  SensorViewModel? _model;
  int _lastSample = 0;
  bool _hasReading = false, _isMissing = false;
  bool _isCollectingCalibration = true; // Calibrates by itself on start
  double _deviation = 0, _detectionStrength = 0;

  final _tick = ValueNotifier(0);

  // In µT. The field of the Earth itself varies by about 1 to 3.
  static const double _minDetectionThreshold = 3.0;

  /// Each word from its strength, 0 to 100, up to the next one.
  static const _levels = [
    (0.0, 'No signal'),
    (10.0, 'Weak'),
    (30.0, 'Moderate'),
    (50.0, 'Strong'),
    (75.0, 'Very strong'),
  ];

  static const _info = [
    InfoText(
      'Hold the phone still, away from metal, and tap Calibrate. Then move it '
      'slowly along the wall or surface and watch the strength. The number is '
      'the change from the baseline.',
    ),
    InfoText(
      'It shows changes in the magnetic field. It cannot tell you what causes '
      'them.',
    ),
    InfoText(
      'A higher sensitivity reacts to smaller changes. Sound and vibration get '
      'faster as the signal gets stronger.',
    ),
    InfoText('Reset clears the baseline, the highest change and the history.'),
  ];

  /// The next reading starts the beeps again.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
    _lifecycle = AppLifecycleListener(onHide: _stopBeeps);
  }

  void _startCalibration() {
    setState(() {
      _calibrationSamples.clear();
      _isCollectingCalibration = true;
      _isCalibrated = false;
      _deviation = _detectionStrength = 0;
    });
    _stopBeeps();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_model != null) return;
    _model = context.read<SensorViewModel>();
    _model!.addListener(_recordReading);
    _recordReading();
  }

  double _strengthFor(double deviation) => deviation < _minDetectionThreshold
      ? 0.0
      : math.min(
          100.0,
          ((deviation - _minDetectionThreshold) / (_sensitivity / 10)) * 100,
        );

  void _recordReading() {
    final model = _model!;
    final available = model.isSensorAvailable('magnetic');
    final missing = model.isSensorMissing('magnetic');
    if (available != _hasReading || missing != _isMissing) {
      setState(() {
        _hasReading = available;
        _isMissing = missing;
      });
    }
    if (!available) {
      _stopBeeps();
      return;
    }
    final version = model.sampleVersion('magnetic');
    if (version == _lastSample) return;
    _lastSample = version;
    final magnitude = model.magneticField;
    if (_isCollectingCalibration) {
      // Ten distinct 5 Hz readings, not ten copies of a displayed value.
      _calibrationSamples.add(magnitude);
      if (_calibrationSamples.length >= 10) {
        _calibrationSamples.sort();
        _calibrate(_calibrationSamples[_calibrationSamples.length ~/ 2]);
      }
      return;
    }
    if (!_isCalibrated) return;
    _smoothedMagnitude =
        _smoothedMagnitude * (1 - _smoothingFactor) +
        magnitude * _smoothingFactor;
    _deviation = (_smoothedMagnitude - _baselineMagnitude).abs();
    _detectionStrength = _strengthFor(_deviation);
    _history.add(_deviation);
    _maxRecorded = math.max(_maxRecorded, _deviation);
    _tick.value++;
    _updateBeeps();
  }

  void _calibrate(double currentMagnitude) {
    setState(() {
      _baselineMagnitude = currentMagnitude;
      _smoothedMagnitude = currentMagnitude;
      _isCalibrated = true;
      _isCollectingCalibration = false;
      _maxRecorded = 0.0;
      _history.clear();
      _calibrationSamples.clear();
    });
  }

  void _resetCalibration() {
    setState(() {
      _isCalibrated = false;
      _baselineMagnitude = 0.0;
      _smoothedMagnitude = 0.0;
      _maxRecorded = 0.0;
      _history.clear();
      _calibrationSamples.clear();
      _isCollectingCalibration = false;
      _deviation = _detectionStrength = 0;
    });
    _stopBeeps();
  }

  void _stopBeeps() => _beepTimer?.cancel();

  void _playBeep() async {
    try {
      HapticFeedback.heavyImpact();

      await _audioPlayer.play(AssetSource('sounds/beep.mp3'), volume: 0.5);
    } catch (e) {
      debugPrint('Beep error: $e');
    }
  }

  void _updateBeeps() {
    if (!_audioEnabled || !_isCalibrated || _detectionStrength <= 1) {
      _stopBeeps();
    } else if (!(_beepTimer?.isActive ?? false)) {
      _beepLater();
    }
  }

  /// Each beep sets the time of the next one, so a changing signal cannot keep
  /// putting the beep off.
  void _beepLater() {
    // From about 1200 ms at strength 1 to 80 ms at 100.
    final interval = math.max(80, 1200 - _detectionStrength * 11.2).toInt();
    _beepTimer = Timer(Duration(milliseconds: interval), () {
      _playBeep();
      _beepLater();
    });
  }

  @override
  void dispose() {
    _model?.removeListener(_recordReading);
    _lifecycle.dispose();
    _beepTimer?.cancel();
    _audioPlayer.dispose();
    _tick.dispose();
    super.dispose();
  }

  /// The change in µT that gives a [strength] of 0 to 100.
  double _deviationFor(double strength) =>
      _minDetectionThreshold + _sensitivity / 10 * strength / 100;

  Widget _live(Widget Function() builder) =>
      ListenableBuilder(listenable: _tick, builder: (_, _) => builder());

  String get _word =>
      _levels.lastWhere((level) => level.$1 <= _detectionStrength).$2;

  Widget _answer() {
    if (!_hasReading) {
      return const ToolAnswer.updating(widest: '88.8', unit: 'µT change');
    }
    if (!_isCalibrated) {
      return ToolAnswer(
        value: '–',
        widest: '88.8',
        unit: 'µT change',
        word: _isCollectingCalibration
            ? 'Hold the phone still'
            : 'Tap Calibrate to start',
      );
    }
    return ToolAnswer(
      // A magnet gives hundreds; a decimal would push the unit off the screen.
      value: formatNumber(_deviation, _deviation < 100 ? 1 : 0),
      widest: '88.8',
      unit: _deviation < 1000 ? 'µT change' : 'µT',
      word: _word,
      tone: WordTone.strong,
      detail: '${_detectionStrength.round()} %',
    );
  }

  Widget _gauge() {
    final colors = Tool.magnetic.panelColors;
    // 4 to 23 µT.
    final max = _deviationFor(100);
    final (big, small) = switch (max) {
      <= 5 => (1, .25),
      <= 12 => (2, .5),
      _ => (5, 1.0),
    };
    final scale = chartScale(
      0,
      math.max(max * .4, _history.isEmpty ? 0 : _history.max),
      least: 1,
      unit: 'µT',
    );
    return GaugeOverStrip(
      gauge: Gauge(
        colors: colors,
        min: 0,
        max: max,
        value: _hasReading && _isCalibrated ? _deviation : null,
        small: small,
        ticks: [
          for (var tick = 0; tick <= max; tick += big)
            (tick.toDouble(), '$tick'),
        ],
        // One zone for each word, up to the full strength.
        zones: [
          0,
          for (final (from, _) in _levels.skip(1)) _deviationFor(from),
          max,
        ],
      ),
      strip: HistoryStrip(
        history: _history,
        min: 0,
        max: scale.max,
        lines: [(scale.max, scale.grid.last.$2)],
        colors: colors,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sampling = _hasReading && _isCollectingCalibration;
    return SensorGate(
      tool: Tool.magnetic,
      info: _info,
      sensor: 'magnetic sensor',
      available: _hasReading,
      missing: _isMissing,
      child: ToolScaffold(
        tool: Tool.magnetic,
        info: _info,
        answer: _live(_answer),
        panel: _live(_gauge),
        facts: _live(
          () => Facts([
            (
              'Total',
              _hasReading ? '${formatNumber(_model!.magneticField)} µT' : '–',
            ),
            (
              'Baseline',
              _isCalibrated ? '${formatNumber(_baselineMagnitude)} µT' : '–',
            ),
            (
              'Highest change',
              _isCalibrated ? '${formatNumber(_maxRecorded)} µT' : '–',
            ),
          ]),
        ),
        controls: [
          // To the right is more sensitive, so 200 is a range of 10.
          SliderRow(
            label: 'Sensitivity',
            value: 210 - _sensitivity,
            min: 10,
            max: 200,
            divisions: 38,
            display: _sensitivity > 136
                ? 'Low'
                : _sensitivity > 73
                ? 'Medium'
                : 'High',
            valueWidth: 72,
            onChanged: (value) {
              setState(() {
                _sensitivity = 210 - value;
                _detectionStrength = _strengthFor(_deviation);
              });
              _updateBeeps();
            },
          ),
          SwitchRow(
            label: 'Sound and vibration',
            value: _audioEnabled,
            onChanged: (value) {
              setState(() => _audioEnabled = value);
              _updateBeeps();
            },
          ),
        ],
        actions: [
          AppButton(
            'Reset',
            kind: AppButtonKind.quiet,
            onPressed: _isCalibrated ? _resetCalibration : null,
          ),
          AppButton(
            sampling ? 'Calibrating' : 'Calibrate',
            onPressed: !_hasReading || sampling ? null : _startCalibration,
          ),
        ],
      ),
    );
  }
}
