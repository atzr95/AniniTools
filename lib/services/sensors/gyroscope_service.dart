import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'vector3_reading.dart';

/// rad/s.
class GyroscopeService {
  static final GyroscopeService _instance = GyroscopeService._internal();
  factory GyroscopeService() => _instance;
  GyroscopeService._internal();

  StreamSubscription? _subscription;
  late final _controller = StreamController<Vector3Reading>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  static const _samplingPeriod = SensorInterval.normalInterval; // 200 ms

  Stream<Vector3Reading> get stream => _controller.stream;

  void _start() {
    _subscription = gyroscopeEventStream(samplingPeriod: _samplingPeriod)
        .listen(
          (event) {
            _controller.add(Vector3Reading(event.x, event.y, event.z));
          },
          onError: (error) {
            debugPrint('Gyroscope error: $error');
            _controller.addError(error);
          },
        );
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
  }
}
