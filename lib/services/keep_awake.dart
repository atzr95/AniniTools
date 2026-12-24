import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// The other side is in MainActivity.kt and AppDelegate.swift.
const _channel = MethodChannel('anini.aninitools/screen');
final _holders = <Object>{};

/// The phone does not lock itself while any [holder] is on.
void keepAwake(Object holder, bool on) {
  final before = _holders.isNotEmpty;
  on ? _holders.add(holder) : _holders.remove(holder);
  final after = _holders.isNotEmpty;
  if (after == before) return;
  _channel
      .invokeMethod<void>('keepAwake', after)
      .catchError(
        (Object e) => debugPrint('Could not change the screen lock: $e'),
      );
}
