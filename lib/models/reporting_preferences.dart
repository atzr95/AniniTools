import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// True for a phone without a sensor, or one that does not allow it: not a
/// crash. The words count only in an error from the phone's side, as one in our
/// own code can hold them too.
bool isDeviceLimit(Object error) => switch (error) {
  PermissionDeniedException() || LocationServiceDisabledException() => true,
  PlatformException() => RegExp(
    'sensor|not available|unavailable|permission denied|magnetometer|gyroscope'
    '|accelerometer|proximity|pressure|barometer|location service|gps',
    caseSensitive: false,
  ).hasMatch('${error.code} ${error.message}'),
  _ => false,
};

class ReportingPreferences extends ChangeNotifier {
  ReportingPreferences(this._prefs, {required this.apply});

  final SharedPreferences _prefs;
  final Future<void> Function(bool enabled) apply;
  bool _enabled = false;
  bool get enabled => _enabled;

  Future<void>? _started;

  /// Sets the saved choice before [apply], which can fail partway: the switch
  /// must not say off while native reporting is on.
  Future<void> initialize() {
    _enabled = _prefs.getBool('optional_app_reports') ?? false;
    return _started = apply(_enabled);
  }

  Future<void> setEnabled(bool enabled) async {
    // The saved choice must not be applied after, or over, the new one.
    await _started?.catchError((_) {});
    try {
      await apply(enabled);
      if (!await _prefs.setBool('optional_app_reports', enabled)) {
        throw StateError('Could not save the reporting choice');
      }
    } catch (_) {
      await apply(_enabled);
      rethrow;
    }
    _enabled = enabled;
    notifyListeners();
  }
}
