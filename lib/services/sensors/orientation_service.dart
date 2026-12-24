import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../models/prefs.dart';

class OrientationService {
  static final OrientationService _instance = OrientationService._internal();
  factory OrientationService() => _instance;
  OrientationService._internal();

  StreamSubscription? _accelSubscription;
  StreamSubscription? _magnetSubscription;
  late final _controller = StreamController<OrientationData>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  // CompassViewModel's smoothing is tuned for this rate.
  static const _samplingPeriod = SensorInterval.normalInterval; // 200 ms

  Stream<OrientationData> get stream => _controller.stream;

  double _accelX = 0, _accelY = 0, _accelZ = 9.8;
  double _magX = 0, _magY = 0, _magZ = 0;
  bool _hasAcceleration = false;
  bool _hasMagneticField = false;

  // Hard-iron calibration: the middle of each axis's range is the phone's own
  // field, subtracted from every sample.
  bool _isCalibrating = false;
  double _magXMin = double.infinity, _magXMax = double.negativeInfinity;
  double _magYMin = double.infinity, _magYMax = double.negativeInfinity;
  double _magZMin = double.infinity, _magZMax = double.negativeInfinity;
  double _magXOffset = 0, _magYOffset = 0, _magZOffset = 0;
  // ponytail: fixed floor. A full turn swings an axis by 2x the Earth's field, so
  // 50-130 µT. Tune it if good figure-8s get rejected in weak-field regions.
  static const _minCalibrationSpread = 30.0; // µT, per axis

  bool get isCalibrating => _isCalibrating;

  void startCalibration() {
    _isCalibrating = true;
    _resetCalibrationBounds();
  }

  /// False (old offsets stay) when the phone did not turn enough: the offsets
  /// would then remove the Earth's field, so the heading, not the phone's own.
  bool stopCalibration() {
    if (!_isCalibrating) return false;
    _isCalibrating = false;

    if (_magXMax - _magXMin < _minCalibrationSpread ||
        _magYMax - _magYMin < _minCalibrationSpread ||
        _magZMax - _magZMin < _minCalibrationSpread) {
      return false;
    }

    _magXOffset = (_magXMax + _magXMin) / 2;
    _magYOffset = (_magYMax + _magYMin) / 2;
    _magZOffset = (_magZMax + _magZMin) / 2;

    if (_keepsOffsets) {
      Prefs().saveCompassOffsets([_magXOffset, _magYOffset, _magZOffset]);
    }
    return true;
  }

  /// An iPhone gives the field with that of its own parts. Android removes its
  /// own part and does it better over time, so an old offset would harm there.
  static bool get _keepsOffsets => defaultTargetPlatform == TargetPlatform.iOS;

  /// Keeps the old offsets. A closing screen must call this: _stop() does not
  /// run while another screen still listens.
  void cancelCalibration() {
    _isCalibrating = false;
    _resetCalibrationBounds();
  }

  void _resetCalibrationBounds() {
    _magXMin = _magYMin = _magZMin = double.infinity;
    _magXMax = _magYMax = _magZMax = double.negativeInfinity;
  }

  void _start() {
    if (_keepsOffsets) {
      if (Prefs().compassOffsets case [final x, final y, final z]) {
        _magXOffset = x;
        _magYOffset = y;
        _magZOffset = z;
      }
    }
    _hasAcceleration = false;
    _hasMagneticField = false;
    _accelSubscription =
        accelerometerEventStream(samplingPeriod: _samplingPeriod).listen(
          (event) {
            _hasAcceleration = true;
            _accelX = event.x;
            _accelY = event.y;
            _accelZ = event.z;

            // Only this callback emits per reading: both would double the rate
            // the smoothing expects, and some phones have no magnetometer.
            _controller.add(_calculateOrientation());
          },
          onError: (error) {
            debugPrint('Accelerometer error: $error');
            _hasAcceleration = false;
            _controller.addError(error);
          },
        );

    _magnetSubscription =
        magnetometerEventStream(samplingPeriod: _samplingPeriod).listen(
          (event) {
            _hasMagneticField = true;
            _magX = event.x;
            _magY = event.y;
            _magZ = event.z;

            if (_isCalibrating) {
              _magXMin = math.min(_magXMin, _magX);
              _magXMax = math.max(_magXMax, _magX);
              _magYMin = math.min(_magYMin, _magY);
              _magYMax = math.max(_magYMax, _magY);
              _magZMin = math.min(_magZMin, _magZ);
              _magZMax = math.max(_magZMax, _magZ);
            }
          },
          onError: (error) {
            debugPrint('Magnetometer error: $error');
            _hasMagneticField = false;
            if (_hasAcceleration) _controller.add(_calculateOrientation());
          },
        );
  }

  OrientationData _calculateOrientation() {
    final pitch = math.atan2(
      _accelY,
      math.sqrt(_accelX * _accelX + _accelZ * _accelZ),
    );
    final roll = math.atan2(-_accelX, _accelZ);

    return OrientationData(
      pitch: pitch,
      roll: roll,
      azimuth: _hasMagneticField
          ? headingOf(
              (_accelX, _accelY, _accelZ),
              (_magX - _magXOffset, _magY - _magYOffset, _magZ - _magZOffset),
            )
          : null,
    );
  }

  /// Where the top of the phone points, in degrees from magnetic north, at any
  /// tilt. Same method as Android's SensorManager.getRotationMatrix.
  @visibleForTesting
  static double headingOf(
    (double, double, double) up,
    (double, double, double) field,
  ) {
    final (ax, ay, az) = up;
    final (mx, my, mz) = field;
    // East is level and square to the field: field x up. North is up x east.
    final eastX = my * az - mz * ay;
    final eastY = mz * ax - mx * az;
    final eastZ = mx * ay - my * ax;
    final northY = az * eastX - ax * eastZ;
    // north is |up| times longer than east.
    final length = math.sqrt(ax * ax + ay * ay + az * az);
    return math.atan2(eastY * length, northY) * 180 / math.pi % 360;
  }

  void _stop() {
    _accelSubscription?.cancel();
    _magnetSubscription?.cancel();
    _accelSubscription = null;
    _magnetSubscription = null;

    cancelCalibration();
  }
}

class OrientationData {
  final double pitch; // Radians
  final double roll; // Radians
  final double? azimuth; // Degrees. Null without a magnetic reading.

  OrientationData({
    required this.pitch,
    required this.roll,
    required this.azimuth,
  });
}
