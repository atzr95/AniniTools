import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:battery_plus/battery_plus.dart';

class BatteryService {
  static final BatteryService _instance = BatteryService._internal();
  factory BatteryService() => _instance;
  BatteryService._internal();

  final Battery _battery = Battery();
  late final _controller = StreamController<BatteryInfo>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  StreamSubscription<BatteryState>? _batteryStateSubscription;

  Stream<BatteryInfo> get stream => _controller.stream;

  Future<void> _start() async {
    await _updateBatteryInfo();

    // During that await the last listener may have left, or a second _start()
    // may have subscribed; going on would leak a subscription.
    if (!_controller.hasListener || _batteryStateSubscription != null) return;

    _batteryStateSubscription = _battery.onBatteryStateChanged.listen(
      (_) => _updateBatteryInfo(),
      // Simulators have no battery: the plugin sends an error event.
      onError: (Object e) {
        debugPrint('Battery state unavailable: $e');
        _controller.addError(e);
      },
    );
  }

  void _stop() {
    _batteryStateSubscription?.cancel();
    _batteryStateSubscription = null;
  }

  Future<void> _updateBatteryInfo() async {
    try {
      final level = await _battery.batteryLevel;
      final state = await _battery.batteryState;

      _controller.add(
        BatteryInfo(
          level: level,
          state: _batteryStateToString(state),
          isCharging: state == BatteryState.charging,
        ),
      );
    } catch (e) {
      debugPrint('Error getting battery info: $e');
      _controller.addError(e);
    }
  }

  String _batteryStateToString(BatteryState state) {
    switch (state) {
      case BatteryState.full:
        return 'Full';
      case BatteryState.charging:
        return 'Charging';
      case BatteryState.discharging:
        return 'Discharging';
      case BatteryState.connectedNotCharging:
        return 'Not Charging';
      default:
        return 'Unknown';
    }
  }
}

class BatteryInfo {
  final int level;
  final String state;
  final bool isCharging;

  BatteryInfo({
    required this.level,
    required this.state,
    required this.isCharging,
  });
}
