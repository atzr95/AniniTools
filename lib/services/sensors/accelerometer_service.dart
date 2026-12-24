import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'vector3_reading.dart';

/// m/s², gravity included.
class AccelerometerService {
  static final AccelerometerService _instance =
      AccelerometerService._internal();
  factory AccelerometerService() => _instance;
  AccelerometerService._internal();

  StreamSubscription<AccelerometerEvent>? _subscription;
  // Runs from the first listener to the last, so one screen can never cut off
  // another screen's data. The other sensor services do the same.
  late final _controller = StreamController<Vector3Reading>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  static const _samplingPeriod = SensorInterval.normalInterval; // 200 ms

  Stream<Vector3Reading> get stream => _controller.stream;

  void _start() {
    _subscription = accelerometerEventStream(samplingPeriod: _samplingPeriod)
        .listen(
          (AccelerometerEvent event) {
            _controller.add(Vector3Reading(event.x, event.y, event.z));
          },
          onError: (error) {
            debugPrint('Accelerometer error: $error');
            _controller.addError(error);
          },
        );
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
  }
}
