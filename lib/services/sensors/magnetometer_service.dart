import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

class MagnetometerService {
  static final MagnetometerService _instance = MagnetometerService._internal();
  factory MagnetometerService() => _instance;
  MagnetometerService._internal();

  StreamSubscription<MagnetometerEvent>? _subscription;
  late final _controller = StreamController<double>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  static const _samplingPeriod = SensorInterval.normalInterval; // 200 ms

  /// Field strength in µT.
  Stream<double> get stream => _controller.stream;

  void _start() {
    _subscription = magnetometerEventStream(samplingPeriod: _samplingPeriod)
        .listen(
          (MagnetometerEvent event) {
            _controller.add(
              math.sqrt(
                event.x * event.x + event.y * event.y + event.z * event.z,
              ),
            );
          },
          onError: (error) {
            debugPrint('Magnetometer error: $error');
            _controller.addError(error);
          },
        );
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
  }
}
