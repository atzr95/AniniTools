import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../viewmodels/compass_viewmodel.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import '../sensors/live.dart';
import 'tool_parts.dart';

/// The place leaves the app only with Copy.
class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  /// Stays true while a new request runs, so the gate does not blink.
  bool _isOff = false;

  static const _info = [
    InfoText(
      'Copy puts both numbers on the clipboard. Paste them in a map app to see '
      'the place, or read them to someone.',
    ),
    InfoText(
      'The circle shows how sure the phone is. You are most likely inside it, '
      'not always at its centre. The arrow shows where you move, not where the '
      'phone points. It is a dot while you stand still. North is up.',
    ),
  ];

  Future<bool> _copy(SensorViewModel model) async {
    try {
      await Clipboard.setData(
        ClipboardData(text: formatForMaps(model.latitude, model.longitude)),
      );
      return true;
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Could not copy. Try again.',
          kind: MessageKind.error,
          aboveButtons: true,
        );
      }
      return false;
    }
  }

  ToolAnswer _answer(SensorViewModel model) {
    final on = model.isSensorAvailable('gps');
    final place = _Coordinates(
      latitude: on ? model.latitude : null,
      longitude: on ? model.longitude : null,
    );
    if (on && !model.isLocationOld) {
      return ToolAnswer.of(
        place,
        word: model.accuracyWord,
        tone: model.isAccurate ? WordTone.plain : WordTone.strong,
        good: model.isAccurate,
        detail: model.gpsAccuracy == 0
            ? null
            // The unit stays with its number when large text takes two lines.
            : 'within '
                  '${formatDistance(model.gpsAccuracy).replaceAll(' ', '\u00a0')}',
      );
    }
    return ToolAnswer.of(
      place,
      // The button says "Try again".
      word: model.isLoadingGPS ? 'Updating' : model.gpsStatus.split('. ').first,
      tone: WordTone.quiet,
    );
  }

  @override
  Widget build(BuildContext context) {
    // GPS brings one reading in a second, so all of it may build again.
    final model = context.watch<SensorViewModel>();
    final on = model.isSensorAvailable('gps'), loading = model.isLoadingGPS;
    _isOff = !model.hasLocationPermission && (_isOff || !loading);
    if (_isOff) {
      return LocationGate(
        tool: Tool.location,
        info: _info,
        model: model,
        message: 'Your position stays on this device.',
      );
    }
    final heading = model.gpsHeading;
    // An old place stays: GPS goes on, and Copy must not move under a finger.
    final retry = !loading && !on;
    return ToolScaffold(
      tool: Tool.location,
      info: _info,
      answer: _answer(model),
      round: true,
      panel: PlaceDial(on: on, accuracy: model.gpsAccuracy, heading: heading),
      facts: Facts([
        ('Height', formatHeight(on ? model.altitude : null)),
        (
          'Speed',
          on && model.gpsSpeedFresh
              ? '${formatNumber(model.gpsSpeedKmh)} km/h'
              : '–',
        ),
        (
          'Moving',
          !on || !model.gpsSpeedFresh
              ? '–'
              : !model.isMoving
              ? 'No'
              : heading == null
              ? 'Yes'
              : CompassViewModel.directionName(heading),
        ),
      ]),
      controls: [if (!on && !loading) LocationSettingsRow(model)],
      why: on || !loading ? null : 'Waiting for GPS',
      actions: [
        if (retry)
          AppButton(
            'Try again',
            key: const ValueKey('retry'),
            onPressed: model.retryLocationPermission,
          ),
        if (on || loading)
          ConfirmButton(
            'Copy',
            key: const ValueKey('copy'),
            doneLabel: 'Copied',
            onPressed: on ? () => _copy(model) : null,
          ),
      ],
    );
  }
}

class _Coordinates extends StatelessWidget {
  const _Coordinates({required this.latitude, required this.longitude});

  final double? latitude, longitude;

  @override
  Widget build(BuildContext context) {
    final style = AppText.coordinates(context);
    TableRow row(String? words) {
      final [number, side] = words?.split(' ') ?? ['–', ''];
      return TableRow(
        children: [
          Text(number, style: style, textAlign: TextAlign.right),
          Padding(
            padding: EdgeInsets.only(left: side.isEmpty ? 0 : AppSpace.tile),
            child: Text(
              side,
              style: style.copyWith(
                color: Ground.around(context).muted,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      );
    }

    final latitude = this.latitude, longitude = this.longitude;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        textDirection: TextDirection.ltr,
        children: [
          row(latitude == null ? null : formatLatitude(latitude, 5)),
          row(longitude == null ? null : formatLongitude(longitude, 5)),
        ],
      ),
    );
  }
}

/// The disc is the accuracy, the edge of the dial is a round number of meters.
class PlaceDial extends StatelessWidget {
  const PlaceDial({
    super.key,
    required this.on,
    required this.accuracy,
    required this.heading,
  });

  final bool on;

  /// Meters, 0 when not known.
  final double accuracy;

  /// Null while the phone stands still.
  final double? heading;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: WakeUp(
      ready: on,
      builder: (awake) => CustomPaint(
        painter: _PlacePainter(
          on: on,
          accuracy: accuracy,
          heading: heading,
          awake: awake,
          edge: AppLayout.of(context).edge,
          font: AppFont.of(context),
          scaler: dialScaler(context),
        ),
        size: Size.infinite,
      ),
    ),
  );
}

class _PlacePainter extends CustomPainter {
  _PlacePainter({
    required this.on,
    required this.accuracy,
    required this.heading,
    required this.awake,
    required this.edge,
    required this.font,
    required this.scaler,
  });

  final bool on;
  final double accuracy, awake, edge;
  final double? heading;
  final TextStyle font;
  final TextScaler scaler;

  static final _disc = Color.lerp(AppColors.onFill, Tool.location.fill, .88)!;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.location.panelColors;
    final radius = [
      size.width / 2 - edge + 8,
      size.height / 2 - 2,
      330.0,
    ].reduce(math.min);
    TextPainter words(String text, double size, [bool strong = false]) =>
        paintedText(
          text,
          on ? colors.text : colors.muted,
          font: font.copyWith(
            fontSize: size,
            height: 1.2,
            fontWeight: strong ? FontWeight.w700 : null,
          ),
          scaler: scaler,
        );
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..drawCircle(Offset.zero, radius, Paint()..color = colors.well);
    final scale = strokePaint(on ? colors.tick : colors.ghost, 1.5);
    for (var degrees = 0; degrees < 360; degrees += 5) {
      if (degrees % 90 == 0) continue;
      final way = Offset.fromDirection(degrees * math.pi / 180, 1);
      final length = degrees % 30 == 0 ? 12 : 6;
      canvas.drawLine(way * (radius - 4), way * (radius - 4 - length), scale);
    }
    for (final (i, letter) in ['N', 'E', 'S', 'W'].indexed) {
      final text = words(letter, 22, true);
      final at = Offset.fromDirection((i - 1) * math.pi / 2, radius - 20);
      text.paint(canvas, at - text.size.center(Offset.zero));
    }
    if (!on) return;

    if (accuracy > 0) {
      // The first of 5, 10, 20, 50 ... with room for its words by the disc.
      var ring = 5.0;
      late TextPainter outside;
      for (var i = 0; i < 30; i++) {
        outside = words(formatDistance(ring), 13);
        final room = radius - 36 - (outside.width + outside.height) * .35;
        if (radius * accuracy / ring <= room) break;
        ring *= const [2, 2, 2.5][i % 3];
      }
      final sure = radius * accuracy / ring;
      canvas
        ..drawCircle(Offset.zero, sure * awake, Paint()..color = _disc)
        ..drawCircle(Offset.zero, sure * awake, strokePaint(colors.ink, 2.5));
      // A small disc has no room for it, and the answer says it too.
      if (sure * awake > 70) {
        final inside = words(formatDistance(accuracy), 16);
        inside.paint(
          canvas,
          Offset(-inside.width / 2, sure * awake - 10 - inside.height),
        );
      }
      final at = Offset.fromDirection(math.pi / 4, radius - 36);
      outside.paint(canvas, at - outside.size.center(Offset.zero));
    }

    final heading = this.heading, ink = Paint()..color = colors.ink;
    if (heading == null) {
      canvas.drawCircle(Offset.zero, 8, ink);
      return;
    }
    drawHeading(canvas, heading, 1.5, ink);
  }

  @override
  bool shouldRepaint(_PlacePainter old) =>
      old.on != on ||
      old.accuracy != accuracy ||
      old.heading != heading ||
      old.awake != awake ||
      old.edge != edge ||
      old.scaler != scaler;
}

/// Draws around the origin. [heading] is in degrees from north.
void drawHeading(Canvas canvas, double heading, double size, Paint paint) {
  canvas
    ..save()
    ..rotate(heading * math.pi / 180)
    ..scale(size)
    ..drawPath(
      Path()..addPolygon(const [
        Offset(0, -20),
        Offset(14, 14),
        Offset(0, 7),
        Offset(-14, 14),
      ], true),
      paint,
    )
    ..restore();
}
