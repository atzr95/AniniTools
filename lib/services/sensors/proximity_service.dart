import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:proximity_sensor/proximity_sensor.dart';

class ProximityService {
  static final ProximityService _instance = ProximityService._internal();
  factory ProximityService() => _instance;
  ProximityService._internal();

  StreamSubscription? _subscription;
  late final _controller = StreamController<bool>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );

  Stream<bool> get stream => _controller.stream;

  void _start() {
    try {
      _subscription = ProximitySensor.events.listen(
        (event) {
          // The plugin sends 1 for near and 0 for far, not a distance.
          _controller.add(event > 0);
        },
        onError: (error) {
          debugPrint('Proximity sensor error: $error');
          _controller.addError(error);
        },
      );
    } catch (e) {
      debugPrint('Error starting proximity sensor: $e');
      _controller.addError(e);
    }
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
  }
}
