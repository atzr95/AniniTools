import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import '../sensors/live.dart';
import 'tool_parts.dart';

/// [height] is from GPS in meters, null without it.
typedef PressureSample = ({DateTime time, double pressure, double? height});

/// Keeps one sample a minute for the trend and the forecast. They start again at
/// another height, as a climb of 17 m lowers the pressure like a storm.
void addPressure(List<PressureSample> samples, PressureSample next) {
  if (samples.isNotEmpty &&
      next.time.difference(samples.last.time) < const Duration(minutes: 1)) {
    return;
  }
  final before = samples.map((sample) => sample.height).nonNulls.firstOrNull;
  final height = next.height;
  if (before != null && height != null && (height - before).abs() > 15) {
    samples.clear();
  }
  samples.add(next);
  if (samples.length > 60) samples.removeAt(0);
}

class AltitudeCalculatorScreen extends StatefulWidget {
  const AltitudeCalculatorScreen({super.key});

  @override
  State<AltitudeCalculatorScreen> createState() =>
      _AltitudeCalculatorScreenState();
}

class _AltitudeCalculatorScreenState extends State<AltitudeCalculatorScreen> {
  static const _standardPressure = 1013.25; // hPa
  double _seaLevelPressure = _standardPressure;
  bool _useManualSeaLevel = false;
  bool _isCalibrated = false;

  // The chart makes heights from the pressures, so its line follows a new sea
  // level pressure as a whole.
  final _pressures = History(), _gpsAltitudes = History();

  final List<PressureSample> _pressureHistory = [];
  SensorViewModel? _model;
  int _lastSample = 0, _lastGpsSample = 0;

  bool _hasReading = false, _isMissing = false;

  /// A GPS place can come without a height.
  bool _hasPlace = false;

  /// From GPS. A copy: the model can lose its height between two updates.
  double? _height;
  bool get _hasGps => _height != null;
  bool _isGpsOld = false, _isLoadingGps = false;

  /// Stays true while a new request runs, so the gate does not blink.
  bool _isOff = false;

  final _tick = ValueNotifier(0);

  static const _info = [
    InfoText(
      'GPS gives height from satellites. The barometer gives height from air '
      'pressure, so it reacts faster but changes with the weather.',
    ),
    InfoText(
      'Match GPS sets the barometer to the GPS height. After that it follows '
      'small changes well. Reset goes back to standard pressure and clears the '
      'chart.',
    ),
    InfoText(
      'Falling pressure often means worse weather, rising pressure better '
      'weather. The forecast needs 15 minutes of readings at one height.',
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
    final available = model.isSensorAvailable('pressure');
    final missing = model.isSensorMissing('pressure');
    final place = model.isSensorAvailable('gps');
    final altitude = place ? model.altitude : null;
    final gps = altitude != null, old = model.isLocationOld;
    final loading = model.isLoadingGPS;
    final off = !model.hasLocationPermission && (_isOff || !loading);
    if (available != _hasReading ||
        missing != _isMissing ||
        place != _hasPlace ||
        gps != _hasGps ||
        old != _isGpsOld ||
        loading != _isLoadingGps ||
        off != _isOff) {
      setState(() {
        _hasReading = available;
        _isMissing = missing;
        _hasPlace = place;
        _isGpsOld = old;
        _isLoadingGps = loading;
        _isOff = off;
      });
    }
    _height = altitude;
    final gpsVersion = model.sampleVersion('gps');
    if (gps && gpsVersion != _lastGpsSample) {
      _lastGpsSample = gpsVersion;
      _gpsAltitudes.add(altitude);
      _tick.value++;
    }
    final version = model.sampleVersion('pressure');
    if (!available || version == _lastSample) return;
    _lastSample = version;
    _pressures.add(model.pressure);
    addPressure(_pressureHistory, (
      time: DateTime.now(),
      pressure: model.pressure,
      height: old ? null : altitude,
    ));
    _tick.value++;
  }

  @override
  void dispose() {
    _model?.removeListener(_recordReading);
    _tick.dispose();
    super.dispose();
  }

  String _getPressureTrend() {
    if (_pressureHistory.length < 2) return 'Collecting';

    final oldPressure = _pressureHistory.first.pressure;
    final newPressure = _pressureHistory.last.pressure;
    final diff = newPressure - oldPressure;

    if (diff.abs() < 0.5) {
      return 'Steady';
    } else if (diff > 0) {
      return 'Rising ${diff.toStringAsFixed(1)} hPa';
    } else {
      return 'Falling ${diff.abs().toStringAsFixed(1)} hPa';
    }
  }

  String _getWeatherPrediction() {
    if (_pressureHistory.length < 2 ||
        _pressureHistory.last.time.difference(_pressureHistory.first.time) <
            const Duration(minutes: 15)) {
      return 'Collecting 15 min';
    }

    final oldPressure = _pressureHistory.first.pressure;
    final newPressure = _pressureHistory.last.pressure;
    final diff = newPressure - oldPressure;

    if (diff > 2.0) {
      return 'Better weather likely';
    } else if (diff > 0.5) {
      return 'May get better';
    } else if (diff < -2.0) {
      return 'Storm or rain likely';
    } else if (diff < -0.5) {
      return 'May get worse';
    } else {
      return 'No change';
    }
  }

  double get _seaLevel =>
      _useManualSeaLevel ? _seaLevelPressure : _standardPressure;

  double get _baroAltitude => _calculateAltitude(_model!.pressure, _seaLevel);

  double _calculateAltitude(double pressure, double seaLevelPressure) {
    if (pressure <= 0 || seaLevelPressure <= 0) return 0.0;

    // Standard atmosphere: h = 44330 * (1 - (P/P0)^(1/5.255))
    return (44330 * (1 - math.pow(pressure / seaLevelPressure, 1 / 5.255)))
        .toDouble();
  }

  bool _calibrateFromGPS() {
    final currentPressure = _model!.pressure;
    // Back-calculate sea level pressure: P0 = P / (1 - h/44330)^5.255
    final ratio = 1 - _height! / 44330;
    if (currentPressure <= 0 || ratio <= 0) {
      showAppMessage(
        context,
        'Could not match. The GPS height or the pressure is not valid.',
        kind: MessageKind.error,
      );
      return false;
    }
    _seaLevelPressure = currentPressure / math.pow(ratio, 5.255);
    _useManualSeaLevel = true;
    _isCalibrated = true;
    _tick.value++;
    return true;
  }

  void _reset() {
    _pressures.clear();
    _gpsAltitudes.clear();
    _seaLevelPressure = _standardPressure;
    _useManualSeaLevel = _isCalibrated = false;
    _tick.value++;
  }

  void _openPressure() => showAppSheet<void>(
    context,
    title: 'Pressure and heights',
    accent: Tool.altitude.active,
    builder: (_, _) => [
      _live(
        () => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_isMissing) ...[
              InfoTable([
                ('Trend', _getPressureTrend()),
                ('Forecast', _getWeatherPrediction()),
                if (_hasReading) ...[
                  ('Pressure', '${formatNumber(_model!.pressure)} hPa'),
                  // Without location the tool itself does not show it.
                  if (_isOff)
                    ('Barometer height', '${formatNumber(_baroAltitude)} m'),
                ],
              ]),
              SwitchRow(
                label: 'Set sea level pressure',
                value: _useManualSeaLevel,
                note: _isCalibrated
                    ? 'Matched to GPS'
                    : 'Use the value of a weather station near you',
                onChanged: (value) {
                  _useManualSeaLevel = value;
                  if (!value) _isCalibrated = false;
                  _tick.value++;
                },
              ),
              SliderRow(
                label: 'Sea level',
                value: _seaLevel,
                min: 950,
                max: 1050,
                divisions: 100,
                display: '${_seaLevel.toStringAsFixed(2)} hPa',
                valueWidth: 112,
                onChanged: _useManualSeaLevel
                    ? (value) {
                        _seaLevelPressure = value;
                        _isCalibrated = false;
                        _tick.value++;
                      }
                    : null,
              ),
              const SizedBox(height: AppSpace.tight),
            ],
            if (_hasGps)
              Facts([
                ('Latitude', formatLatitude(_model!.latitude, 6)),
                ('Longitude', formatLongitude(_model!.longitude, 6)),
              ]),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.group),
      const OptionGroup(
        'Reference heights',
        children: [
          InfoTable([
            ('Sea level', '0 m'),
            ('Petronas Towers', '452 m'),
            ('Denver, Colorado', '1,609 m'),
            ('La Paz, Bolivia', '3,640 m'),
            ('Mount Kinabalu', '4,095 m'),
            ('Everest base camp', '5,364 m'),
            ('Everest', '8,849 m'),
            ('Passenger plane', '10,000 to 12,000 m'),
          ]),
        ],
      ),
    ],
  );

  Widget _live(Widget Function() builder) =>
      ListenableBuilder(listenable: _tick, builder: (_, _) => builder());

  Widget _hills() {
    final baro = History();
    for (final reading in _pressures.samples) {
      baro.add(_calculateAltitude(reading.value, _seaLevel), reading.time);
    }
    return HeightHills(barometer: baro, gps: _gpsAltitudes, height: _height);
  }

  @override
  Widget build(BuildContext context) {
    final model = _model!;
    // While a place is there GPS goes on, so there is nothing to try again.
    final failed = !_hasPlace && !_isLoadingGps;
    final more = _live(
      () => ListRow(
        label: 'Pressure and heights',
        value: _isMissing ? 'No barometer' : _getPressureTrend(),
        end: RowEnd.next,
        height: AppSize.button,
        onTap: _openPressure,
      ),
    );
    return SensorGate(
      tool: Tool.altitude,
      info: _info,
      sensor: 'pressure sensor',
      // GPS alone is enough for a height.
      available: _hasReading || _isMissing || _hasGps,
      missing: false,
      child: _isOff
          ? LocationGate(
              tool: Tool.altitude,
              info: _info,
              model: model,
              message: 'Height comes from GPS.',
              caption: Padding(
                padding: const EdgeInsets.only(top: AppSpace.group),
                child: more,
              ),
            )
          : ToolScaffold(
              tool: Tool.altitude,
              info: _info,
              answer: _live(
                () => _hasGps
                    ? ToolAnswer(
                        value: formatNumber(_height!),
                        widest: '88.8',
                        unit: 'm',
                        word: '${formatNumber(_height! * 3.28084)} ft',
                        detail: _isGpsOld ? 'Old reading' : 'from GPS',
                      )
                    : GpsAnswer(
                        model,
                        widest: '88.8',
                        unit: 'm',
                        lacks: 'No height yet',
                      ),
              ),
              panel: _live(_hills),
              facts: _isMissing
                  ? null
                  : _live(
                      () => Facts([
                        (
                          'Barometer',
                          _hasReading
                              ? '${formatNumber(_baroAltitude)} m'
                              : '–',
                        ),
                        (
                          'Difference',
                          _hasReading && _hasGps
                              ? formatHeight((_baroAltitude - _height!).abs())
                              : '–',
                        ),
                        (
                          'Pressure',
                          _hasReading
                              ? '${formatNumber(model.pressure)} hPa'
                              : '–',
                        ),
                      ]),
                    ),
              controls: [if (failed) LocationSettingsRow(model), more],
              why: failed || _hasGps && !_isGpsOld ? null : 'Waiting for GPS',
              actions: [
                AppButton(
                  'Reset',
                  kind: AppButtonKind.quiet,
                  onPressed: _reset,
                ),
                if (failed)
                  AppButton(
                    'Try again',
                    key: const ValueKey('retry'),
                    onPressed: model.retryLocationPermission,
                  )
                else if (!_isMissing)
                  ConfirmButton(
                    'Match GPS',
                    key: const ValueKey('match'),
                    doneLabel: 'Matched',
                    onPressed: _hasGps && !_isGpsOld && _hasReading
                        ? _calibrateFromGPS
                        : null,
                  ),
              ],
            ),
    );
  }
}

class HeightHills extends StatelessWidget {
  const HeightHills({
    super.key,
    required this.barometer,
    required this.gps,
    required this.height,
  });

  final History barometer, gps;

  /// From GPS, in meters. Null without it.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final edge = AppLayout.of(context).edge, font = AppFont.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final numbers = dialScaler(context);
    // Without GPS the tape follows the barometer.
    final middle = height ?? barometer.samples.lastOrNull?.value;
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: middle ?? 0),
        duration: AppMotion.less(context) ? Duration.zero : betweenReadings,
        builder: (_, at, _) => CustomPaint(
          painter: _HillsPainter(
            this,
            middle == null ? null : at,
            edge: edge,
            font: font,
            scaler: scaler,
            numbers: numbers,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _HillsPainter extends CustomPainter {
  _HillsPainter(
    this.hills,
    this.height, {
    required this.edge,
    required this.font,
    required this.scaler,
    required this.numbers,
  }) : _newest = (
         hills.barometer.samples.lastOrNull,
         hills.gps.samples.lastOrNull,
       );

  final HeightHills hills;

  /// In the middle of the tape, in meters. Null before any reading.
  final double? height;
  final double edge;
  final TextStyle font;
  final TextScaler scaler, numbers;

  /// The histories change in place; a new last reading says that they did.
  final Object _newest;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.altitude.panelColors;
    TextPainter text(String words) =>
        paintedText(words, colors.text, font: font, scaler: scaler);
    final old = text('60 s ago'), now = text('Now');
    final barometer = hills.barometer, gps = hills.gps;
    final lines = [barometer, gps].where((line) => !line.isEmpty);
    final height = this.height ?? 0, middle = size.height * .46;

    // One tick is 1 m, or 2, 5, 10 ... until both lines fit with their names.
    final each = (size.height / 22).clamp(11.0, 24.0);
    final over = middle - 12 - old.height;
    final under = size.height - middle - 20 - 2 * old.height;
    var step = 1.0;
    bool tooHigh(History line) =>
        (line.max - height) / step * each > over ||
        (height - line.min) / step * each > under;
    for (var i = 1; i < 15 && lines.any(tooHigh); i++) {
      step = const [1.0, 2.0, 5.0][i % 3] * math.pow(10, i ~/ 3);
    }
    double y(double meters) => middle - (meters - height) / step * each;

    final ticks = <({double y, bool long, TextPainter? number})>[];
    final lowest = (height / step - (size.height - 8 - middle) / each).ceil();
    for (var i = lowest; y(i * step) >= 8; i++) {
      final long = i % 5 == 0;
      ticks.add((
        y: y(i * step),
        long: long,
        number: long && this.height != null
            ? paintedText(
                formatNumber(i * step, 0),
                colors.text,
                font: font.copyWith(fontSize: 16, height: 1.2),
                scaler: numbers,
              )
            : null,
      ));
    }
    final widest = ticks
        .map((tick) => tick.number?.width ?? 0)
        .fold(40.0, math.max);
    final end = size.width - edge - 44 - widest, tape = end + 14;

    if (lines.isNotEmpty) {
      final last = lines
          .map((line) => line.samples.last.time)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      final gpsOver =
          lines.length == 2 &&
          gps.samples.last.value > barometer.samples.last.value;
      for (final (line, color, area, name, above) in [
        (barometer, colors.tick, .09, 'Barometer', !gpsOver),
        (gps, colors.ink, .11, 'GPS', gpsOver),
      ]) {
        final runs = traceOf(line, width: end, y: y, now: last);
        if (runs.isEmpty) continue;
        drawTrace(
          canvas,
          runs,
          color,
          area: colors.ink.withValues(alpha: area),
          bottom: size.height,
        );
        final word = text(name);
        final beside = runs
            .expand((run) => run)
            .where((point) => point.dx < edge + word.width + AppSpace.tight)
            .map((point) => point.dy);
        final start = runs.first.first;
        final at = beside.isEmpty
            ? start.dy
            : beside.reduce(above ? math.min : math.max);
        word.paint(
          canvas,
          // A short line has its name in front of it.
          beside.isEmpty
              ? start - Offset(AppSpace.tight + word.width, word.height / 2)
              : Offset(edge, above ? at - 10 - word.height : at + 12),
        );
      }
    }

    for (final (y: at, :long, :number) in ticks) {
      canvas.drawLine(
        Offset(tape, at),
        Offset(tape + (long ? 22 : 12), at),
        strokePaint(long ? colors.text : colors.tick, long ? 2.5 : 1.5),
      );
      // The mark needs the place of the number beside it.
      if (number == null ||
          hills.height != null && (at - middle).abs() < number.height / 2 + 6) {
        continue;
      }
      number.paint(canvas, Offset(tape + 30, at - number.height / 2));
    }
    if (hills.height != null) {
      canvas
        ..drawPath(
          Path()..addPolygon([
            Offset(end, middle),
            Offset(end + 14, middle - 9),
            Offset(end + 14, middle + 9),
          ], true),
          Paint()..color = colors.text,
        )
        ..drawLine(
          Offset(tape, middle),
          Offset(size.width, middle),
          strokePaint(colors.text, 3),
        );
    }
    final foot = size.height - 6 - old.height;
    old.paint(canvas, Offset(edge, foot));
    now.paint(canvas, Offset(end - 6 - now.width, foot));
  }

  @override
  bool shouldRepaint(_HillsPainter old) =>
      old._newest != _newest ||
      old.height != height ||
      old.hills.height != hills.height ||
      old.edge != edge ||
      old.scaler != scaler;
}
