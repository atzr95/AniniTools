import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

class PressureService {
  static final PressureService _instance = PressureService._internal();
  factory PressureService() => _instance;
  PressureService._internal();

  StreamSubscription? _subscription;
  late final _controller = StreamController<double>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );

  /// hPa.
  Stream<double> get stream => _controller.stream;

  void _start() {
    _subscription = barometerEventStream().listen(
      (event) {
        _controller.add(event.pressure);
      },
      onError: (error) {
        debugPrint('Pressure sensor error: $error');
        _controller.addError(error);
      },
    );
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
  }
}
