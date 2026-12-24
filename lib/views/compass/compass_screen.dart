import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../viewmodels/compass_viewmodel.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import '../sensors/live.dart';
import '../sensors/location_actions.dart';

/// Never asks for location by itself: only the Location row does.
class CompassScreen extends StatefulWidget {
  const CompassScreen({super.key});

  @override
  State<CompassScreen> createState() => _CompassScreenState();
}

class _CompassScreenState extends State<CompassScreen> {
  final _model = CompassViewModel(), _place = SensorViewModel();

  static const _info = [
    InfoText(
      'Hold the phone flat until the dot is in the ring. The heading is from '
      'magnetic north, not true north.',
    ),
    InfoText(
      'If the heading is wrong, tap Calibrate, turn the phone in a figure 8, '
      'then tap Finish.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _model.startSensors();
    _place.startPlace();
  }

  @override
  void dispose() {
    _model.dispose();
    _place.dispose();
    super.dispose();
  }

  /// True once a calibration is applied.
  bool _calibrate() {
    if (!_model.isCalibrating) {
      _model.startCalibration();
      return false;
    }
    final applied = _model.stopCalibration();
    if (!applied) {
      showAppMessage(
        context,
        'Not enough turning. Try again.',
        kind: MessageKind.error,
      );
    }
    return applied;
  }

  String get _caption {
    if (_model.isCalibrating) {
      return 'Turn the phone in a figure 8, then tap Finish';
    }
    return _model.hasHeading
        ? 'From magnetic north'
        : 'Waiting for the magnetic sensor';
  }

  void _openLocation() {
    final (title, text) = !_place.hasLocationPermission
        ? ('Location is off', 'Location access is needed for GPS coordinates.')
        : _place.isLocationServiceOff
        ? ('Location is off', 'Location services are off on this device.')
        : ('No GPS signal', 'GPS works best outside or near a window.');
    showAppLayer<void>(
      context,
      builder: (context) {
        VoidCallback then(VoidCallback action) => () {
          Navigator.pop(context);
          action();
        };
        return AppSheet(
          title: title,
          icon: Icons.location_off,
          iconColor: Tool.compass.accent,
          buttons: LocationActions(
            allowed: _place.hasLocationPermission,
            serviceOff: _place.isLocationServiceOff,
            onStart: then(_place.retryLocationPermission),
            onAppSettings: then(_place.openAppSettings),
            onLocationSettings: then(_place.openLocationSettings),
          ),
          children: [Text(text, style: AppText.bodyMuted)],
        );
      },
    );
  }

  Widget _when<M, T>(T Function(M model) select, Widget Function() builder) =>
      Selector<M, T>(
        selector: (_, model) => select(model),
        builder: (_, _, _) => builder(),
      );

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: _model),
      ChangeNotifierProvider.value(value: _place),
    ],
    child: _when(
      (CompassViewModel model) =>
          (model.hasHeading, model.isHeadingMissing, model.isCalibrating),
      () => _when(
        (SensorViewModel place) => (
          place.hasLocationPermission,
          place.isLoadingGPS,
          place.isSensorAvailable('gps'),
          place.gpsStatus,
        ),
        _screen,
      ),
    ),
  );

  Widget _screen() {
    final on = _model.hasHeading;
    final fix = _place.isSensorAvailable('gps');
    final place = fix || _place.isLoadingGPS;
    return SensorGate(
      tool: Tool.compass,
      info: _info,
      sensor: 'magnetic sensor',
      available: on,
      missing: _model.isHeadingMissing,
      child: ToolScaffold(
        tool: Tool.compass,
        info: _info,
        answer: _when(
          (CompassViewModel model) =>
              (model.heading.round(), model.getFullDirectionName()),
          () => on
              ? ToolAnswer(
                  value: '${_model.heading.round() % 360}',
                  widest: '888',
                  unit: '°',
                  word: _model.getFullDirectionName(),
                )
              : const ToolAnswer.updating(widest: '888', unit: '°'),
        ),
        round: true,
        panel: _when(
          (CompassViewModel model) => (model.heading, model.pitch, model.roll),
          () => CompassDial(
            heading: on ? _model.heading : null,
            tilt: Offset(_model.pitch, _model.roll) * (180 / math.pi),
          ),
        ),
        caption: ToolCaption(_caption),
        facts: place
            ? _when(
                (SensorViewModel place) =>
                    (place.latitude, place.longitude, place.altitude),
                () => Facts(
                  fix
                      ? [
                          ('Latitude', formatLatitude(_place.latitude)),
                          ('Longitude', formatLongitude(_place.longitude)),
                          ('GPS altitude', formatHeight(_place.altitude)),
                        ]
                      : const [
                          ('Latitude', '–'),
                          ('Longitude', '–'),
                          ('GPS altitude', '–'),
                        ],
                ),
              )
            : null,
        controls: [
          if (!place)
            ListRow(
              label: 'Location',
              icon: Icons.location_off,
              value: _place.isLocationOff ? 'Off' : 'No signal',
              end: RowEnd.next,
              height: AppSize.button,
              onTap: _openLocation,
            ),
        ],
        actions: [
          ConfirmButton(
            _model.isCalibrating ? 'Finish' : 'Calibrate',
            onPressed: on ? _calibrate : null,
          ),
        ],
      ),
    );
  }
}

/// The bright arc is the angle from north to where you look. The dot in the
/// middle goes to the high side.
class CompassDial extends StatefulWidget {
  const CompassDial({super.key, required this.heading, required this.tilt});

  /// Degrees, already smooth. Null before the first reading.
  final double? heading;

  /// Pitch and roll in degrees.
  final Offset tilt;

  @override
  State<CompassDial> createState() => _CompassDialState();
}

class _CompassDialState extends State<CompassDial> {
  final _words = <(String, double), TextPainter>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _words.clear();
  }

  @override
  Widget build(BuildContext context) {
    final heading = widget.heading;
    final edge = AppLayout.of(context).edge, font = AppFont.of(context);
    final scaler = dialScaler(context);
    TextPainter word(String text, double size) =>
        _words[(text, size)] ??= paintedText(
          text,
          text == 'N' ? _DialPainter.north : _DialPainter.colors.text,
          font: font.copyWith(
            fontSize: size,
            height: 1.2,
            fontWeight: 'NESW'.contains(text) ? FontWeight.w700 : null,
          ),
          scaler: scaler,
        );
    return RepaintBoundary(
      child: WakeUp(
        ready: heading != null,
        builder: (awake) => TweenAnimationBuilder<Offset>(
          tween: Tween(end: widget.tilt),
          duration: AppMotion.less(context) ? Duration.zero : betweenReadings,
          builder: (_, tilt, _) => CustomPaint(
            painter: _DialPainter(
              heading: heading == null ? null : heading - 60 * (1 - awake),
              tilt: tilt,
              edge: edge,
              scaler: scaler,
              word: word,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.heading,
    required this.tilt,
    required this.edge,
    required this.scaler,
    required this.word,
  });

  final double? heading;
  final Offset tilt;
  final double edge;
  final TextScaler scaler;
  final TextPainter Function(String text, double size) word;

  // The dial is deeper than on other tools, so north is the only bright red.
  static final colors = Tool.compass.panelColors;
  static final _dial = Color.lerp(colors.page, AppColors.stage, .58)!;
  static Color _light(double t) => Color.lerp(_dial, AppColors.onFill, t)!;
  static final _short = (light: _light(.34), dark: _light(.12));
  static final _long = (light: _light(.52), dark: _light(.26));
  static final north = Tool.compass.accent;
  static final _north = (
    light: north,
    dark: Color.lerp(AppColors.stage, north, .62)!,
  );

  static double _radians(double degrees) => degrees * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = [
      size.width / 2 - edge + 8,
      size.height / 2 - 14,
      330.0,
    ].reduce(math.min);
    final grow = math.sqrt(radius / 165), band = 42 * grow;
    final face = radius - band;
    canvas
      ..translate(size.width / 2, size.height / 2 + 10)
      ..drawCircle(Offset.zero, radius, Paint()..color = colors.well)
      ..drawCircle(Offset.zero, face, Paint()..color = _dial)
      ..drawPath(
        Path()..addPolygon([
          Offset(0, -radius - 2),
          Offset(-9, -radius - 17),
          Offset(9, -radius - 17),
        ], true),
        Paint()..color = colors.text,
      );

    final heading = this.heading;
    if (heading != null) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: face),
        -math.pi / 2,
        _radians(CompassViewModel.normalizeAngleDiff(-heading)),
        false,
        strokePaint(north, 4),
      );
    }
    canvas
      ..save()
      ..rotate(_radians(-(heading ?? 0)));
    final line = strokePaint(heading == null ? colors.ghost : colors.tick, 1.5);
    for (var degrees = 0; degrees < 360; degrees += 3) {
      if (degrees % 30 == 0) continue;
      final way = Offset.fromDirection(_radians(degrees.toDouble()));
      final length = (degrees % 15 == 0 ? 10 : 6) * grow;
      canvas.drawLine(way * (radius - 4), way * (radius - 4 - length), line);
    }
    if (heading != null) {
      for (var i = 0; i < 4; i++) {
        _drawPoint(canvas, 45 + i * 90, face * .56, face * .115, _short);
      }
      for (var i = 0; i < 4; i++) {
        final color = i == 0 ? _north : _long;
        _drawPoint(canvas, i * 90, face * .86, face * .155, color);
      }
    }
    canvas.restore();

    if (heading != null) {
      // Large numbers do not fit between the ticks and the dial.
      final numbers = word('330', 14 * grow).width < band * .76;
      for (var degrees = 0; degrees < 360; degrees += 30) {
        final letter = degrees % 90 == 0 ? 'NESW'[degrees ~/ 90] : null;
        if (letter == null && !numbers) continue;
        final text = letter == null
            ? word('$degrees', 14 * grow)
            : word(letter, 22 * grow);
        final at = Offset.fromDirection(
          _radians(degrees - heading - 90),
          radius - band * .62,
        );
        text.paint(canvas, at - text.size.center(Offset.zero));
      }
    }

    final hub = face * .2, flat = tilt.distance < 2;
    canvas
      ..drawCircle(Offset.zero, hub, Paint()..color = _dial)
      ..drawCircle(
        Offset.zero,
        hub,
        strokePaint(heading != null && flat ? colors.good : colors.tick, 2),
      )
      ..drawCircle(Offset.zero, hub * .42, strokePaint(_short.light, 1.5));
    if (heading == null) return;
    canvas.drawCircle(
      bubbleOffset(tilt.dx, tilt.dy, each: hub * .15, limit: hub * .55),
      hub * .34,
      Paint()..color = flat ? colors.good : colors.text,
    );
  }

  void _drawPoint(
    Canvas canvas,
    double degrees,
    double length,
    double wide,
    ({Color light, Color dark}) color,
  ) {
    canvas
      ..save()
      ..rotate(_radians(degrees));
    for (final (side, paint) in [(-wide, color.light), (wide, color.dark)]) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(0, -length),
          Offset(side, -wide),
          Offset.zero,
        ], true),
        Paint()..color = paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.heading != heading ||
      old.tilt != tilt ||
      old.edge != edge ||
      old.scaler != scaler;
}
