import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

import 'vector3_reading.dart';

/// m/s², gravity removed.
class LinearAccelerationService {
  static final LinearAccelerationService _instance =
      LinearAccelerationService._internal();
  factory LinearAccelerationService() => _instance;
  LinearAccelerationService._internal();

  StreamSubscription<UserAccelerometerEvent>? _subscription;
  late final _controller = StreamController<Vector3Reading>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  static const _samplingPeriod = SensorInterval.normalInterval; // 200 ms

  Stream<Vector3Reading> get stream => _controller.stream;

  void _start() {
    _subscription =
        userAccelerometerEventStream(samplingPeriod: _samplingPeriod).listen(
          (UserAccelerometerEvent event) {
            _controller.add(Vector3Reading(event.x, event.y, event.z));
          },
          onError: (error) {
            _controller.addError(error);
          },
        );
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
  }
}
