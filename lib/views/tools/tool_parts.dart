import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import '../sensors/live.dart';

typedef ChartScale = ({double min, double max, List<(double, String)> grid});

/// Four even steps. A step is 1, 2 or 5 times [least], or ten times that.
ChartScale chartScale(
  double low,
  double high, {
  required double least,
  required String unit,
}) {
  var step = least;
  double bottom() => (low / step).floorToDouble() * step;
  for (var i = 1; bottom() + 4 * step < high; i++) {
    step = least * const [1, 2, 5][i % 3] * math.pow(10, i ~/ 3);
  }
  final min = bottom(), digits = step < 1 ? 1 : 0;
  return (
    min: min,
    max: min + 4 * step,
    grid: [
      (min, ''),
      for (var i = 1; i <= 4; i++)
        (
          min + i * step,
          '${formatNumber(min + i * step, digits)}${i == 4 ? ' $unit' : ''}',
        ),
    ],
  );
}

/// After a failed request it names the settings: the phone may not ask again.
class AccessGate extends StatefulWidget {
  const AccessGate({
    super.key,
    required this.tool,
    required this.info,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.asking,
    required this.onAction,
    required this.onSettings,
    this.caption,
  });

  final Tool tool;
  final List<Widget> info;
  final IconData icon;
  final String title, message, actionLabel;

  /// What the app does now, while a request runs. Else null.
  final String? asking;
  final VoidCallback onAction, onSettings;
  final Widget? caption;

  @override
  State<AccessGate> createState() => _AccessGateState();
}

class _AccessGateState extends State<AccessGate> {
  bool _asked = false;

  @override
  Widget build(BuildContext context) => PermissionGate(
    tool: widget.tool,
    info: widget.info,
    icon: widget.icon,
    title: widget.title,
    message:
        widget.asking ??
        (_asked ? 'Allow access in the app settings.' : widget.message),
    actionLabel: widget.actionLabel,
    onAction: widget.asking != null
        ? null
        : () {
            setState(() => _asked = true);
            widget.onAction();
          },
    onSettings: widget.onSettings,
    caption: widget.caption,
  );
}

class MicrophoneGate extends StatelessWidget {
  const MicrophoneGate({
    super.key,
    required this.tool,
    required this.info,
    required this.model,
    required this.off,
    required this.available,
    required this.child,
  });

  final Tool tool;
  final List<Widget> info;
  final SensorViewModel model;

  /// Keep it true while a new request runs, so the gate does not blink.
  final bool off;
  final bool available;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final asking = model.isRequestingSound ? model.soundStatus : null;
    if (off && model.soundPermissionDenied) {
      return AccessGate(
        tool: tool,
        info: info,
        icon: Icons.mic_off,
        title: 'Microphone is off',
        message: 'Audio stays on this device.',
        actionLabel: 'Enable microphone',
        asking: asking,
        onAction: model.retrySoundMonitoring,
        onSettings: model.openAppSettings,
      );
    }
    if (off) {
      return PermissionGate(
        tool: tool,
        info: info,
        icon: Icons.mic_off,
        title: 'Microphone unavailable',
        message: asking ?? 'Another app may be using it.',
        actionLabel: 'Try again',
        onAction: asking != null ? null : model.retrySoundMonitoring,
        onSettings: model.openAppSettings,
      );
    }
    return SensorGate(
      tool: tool,
      info: info,
      sensor: 'microphone',
      available: available,
      missing: false,
      child: child,
    );
  }
}

class LocationGate extends StatelessWidget {
  const LocationGate({
    super.key,
    required this.tool,
    required this.info,
    required this.model,
    required this.message,
    this.caption,
  });

  final Tool tool;
  final List<Widget> info;
  final SensorViewModel model;
  final String message;

  /// The part of the tool that works without location.
  final Widget? caption;

  @override
  Widget build(BuildContext context) => AccessGate(
    tool: tool,
    info: info,
    icon: Icons.location_off,
    title: 'Location is off',
    message: message,
    actionLabel: 'Enable location',
    asking: model.isLoadingGPS ? 'Checking location access...' : null,
    onAction: model.retryLocationPermission,
    onSettings: model.openAppSettings,
    caption: caption,
  );
}

class GpsAnswer extends StatelessWidget {
  const GpsAnswer(
    this.model, {
    super.key,
    required this.widest,
    required this.unit,
    required this.lacks,
  });

  final SensorViewModel model;
  final String widest, unit;

  /// For a place that came without this number.
  final String lacks;

  @override
  Widget build(BuildContext context) => model.isLoadingGPS
      ? ToolAnswer.updating(widest: widest, unit: unit)
      : ToolAnswer(
          value: '–',
          widest: widest,
          unit: unit,
          // The button says "Try again".
          word: model.isSensorAvailable('gps') && !model.isLocationOld
              ? lacks
              : model.gpsStatus.split('. ').first,
          tone: WordTone.quiet,
        );
}

class LocationSettingsRow extends StatelessWidget {
  const LocationSettingsRow(this.model, {super.key});

  final SensorViewModel model;

  @override
  Widget build(BuildContext context) => ListRow(
    label: 'Location settings',
    end: RowEnd.next,
    height: AppSize.button,
    onTap: model.openLocationSettings,
  );
}
