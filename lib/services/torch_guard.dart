import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Android only: an iPhone turns its torch off when the app goes away.
const _channel = MethodChannel('anini.aninitools/screen');

/// Turns the torch off after [time], also while the phone sleeps. Null cancels.
Future<void> torchOffIn(Duration? time) async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _channel.invokeMethod<void>('torchOffIn', time?.inMilliseconds);
  } catch (e) {
    debugPrint('Could not plan the auto-off: $e');
  }
}

/// Another app or the quick settings may have turned it off.
Future<bool> torchIsOn() async {
  try {
    return await _channel.invokeMethod<bool>('torchIsOn') ?? true;
  } catch (e) {
    debugPrint('Could not read the torch: $e');
    return true;
  }
}
