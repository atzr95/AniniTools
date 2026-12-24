import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import '../services/sensors/orientation_service.dart';

/// Tilt and heading. The place comes from SensorViewModel. Its sensors stop by
/// themselves while the app is in the background.
class CompassViewModel extends ChangeNotifier {
  CompassViewModel() {
    _lifecycle = AppLifecycleListener(
      onHide: _onHide,
      onResume: () => _startAgain?.call(),
    );
  }

  late final AppLifecycleListener _lifecycle;

  /// Set only in the background, for what ran before.
  VoidCallback? _startAgain;

  final OrientationService _orientationService = OrientationService();
  StreamSubscription<OrientationData>? _orientationSubscription;
  Timer? _notifyTimer;
  bool _sensorDataChanged = false;

  double _heading = 0.0; // Degrees from magnetic north (0-360)
  double _displayHeading = 0.0;
  bool _hasHeading = false;
  bool _tiltMissing = false;
  bool _hasTilt = false;

  /// Tilt readings in a row without a heading.
  int _withoutHeading = 0;
  static const _headingPatience = 10; // 2 s at 5 Hz

  // Radians.
  double _pitch = 0.0;
  double _roll = 0.0;

  // Tuned for a heading at 5 Hz and a display at 30 fps. Same needle speed as
  // 0.15 at 10 Hz and 0.25 at 60 fps.
  static const double _headingAlpha = 0.28; // 1 - 0.85^2
  static const double _displayAlpha = 0.44; // 1 - 0.75^2

  static const _directionNames = [
    'North',
    'Northeast',
    'East',
    'Southeast',
    'South',
    'Southwest',
    'West',
    'Northwest',
  ];

  double get heading => _displayHeading;
  bool get hasHeading => _hasHeading;

  bool get hasTilt => _hasTilt;

  bool get isTiltMissing => _tiltMissing;

  /// Tilt readings that keep coming without a heading mean no magnetic sensor.
  bool get isHeadingMissing =>
      _tiltMissing || _withoutHeading >= _headingPatience;
  double get pitch => _pitch;
  double get roll => _roll;

  /// After [pauseSensors] the last values stay.
  void startSensors() {
    _startSensorStreams();
    _startSmoothAnimation();
  }

  void pauseSensors() {
    _startAgain = null;
    _notifyTimer?.cancel();
    _orientationSubscription?.cancel();
  }

  void _onHide() {
    if (!(_notifyTimer?.isActive ?? false)) return;
    pauseSensors();
    _startAgain = () {
      _startAgain = null;
      startSensors();
    };
  }

  void _startSmoothAnimation() {
    _notifyTimer?.cancel();
    _notifyTimer = Timer.periodic(const Duration(milliseconds: 33), (timer) {
      final nextHeading = _applySmoothing(
        _displayHeading,
        _heading,
        _displayAlpha,
      );
      final headingChanged =
          normalizeAngleDiff(nextHeading - _displayHeading).abs() > 0.05;
      _displayHeading = nextHeading;
      if (headingChanged || _sensorDataChanged) {
        _sensorDataChanged = false;
        notifyListeners();
      }
    });
  }

  void _startSensorStreams() {
    _orientationSubscription?.cancel();
    _orientationSubscription = _orientationService.stream.listen(
      (data) {
        final azimuth = data.azimuth;
        final hasHeading = azimuth != null;
        _tiltMissing = false;
        _withoutHeading = hasHeading ? 0 : _withoutHeading + 1;
        if (!_hasTilt ||
            _withoutHeading == _headingPatience ||
            data.pitch != _pitch ||
            data.roll != _roll ||
            hasHeading != _hasHeading ||
            (azimuth != null &&
                normalizeAngleDiff(azimuth - _heading).abs() > 0.05)) {
          _sensorDataChanged = true;
        }
        // The first reading counts at once, or the needle would sweep from north.
        if (azimuth != null) {
          _heading = _hasHeading
              ? _applySmoothing(_heading, azimuth, _headingAlpha)
              : _displayHeading = azimuth;
        }
        _hasHeading = hasHeading;
        _hasTilt = true;
        _pitch = data.pitch;
        _roll = data.roll;
        // The display timer calls notifyListeners().
      },
      onError: (Object error) {
        _hasHeading = false;
        _tiltMissing = true;
        _sensorDataChanged = true;
      },
    );
  }

  double _applySmoothing(double oldValue, double newValue, double alpha) {
    return normalizeAngle(
      oldValue + alpha * normalizeAngleDiff(newValue - oldValue),
    );
  }

  /// -180 to 180. The modulo alone would turn +180 into -180 and make the needle
  /// change direction halfway.
  static double normalizeAngleDiff(double diff) =>
      diff.abs() <= 180 ? diff : (diff + 540) % 360 - 180;

  /// Dart's % is never negative.
  static double normalizeAngle(double angle) => angle % 360;

  /// 0 = N, 1 = NE, ...
  static int directionIndex(double heading) => ((heading + 22.5) ~/ 45) % 8;

  String getFullDirectionName() => directionName(_displayHeading);
  static String directionName(double heading) =>
      _directionNames[directionIndex(heading)];

  void startCalibration() {
    _orientationService.startCalibration();
    notifyListeners();
  }

  /// False when the phone did not turn enough; the old calibration stays.
  bool stopCalibration() {
    final applied = _orientationService.stopCalibration();
    notifyListeners();
    return applied;
  }

  bool get isCalibrating => _orientationService.isCalibrating;

  @override
  void dispose() {
    _lifecycle.dispose();
    _notifyTimer?.cancel();
    // The shared service resets itself only when no screen listens any more.
    _orientationService.cancelCalibration();
    _orientationSubscription?.cancel();
    super.dispose();
  }
}
