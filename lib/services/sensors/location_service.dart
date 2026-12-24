import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  StreamSubscription<Position>? _subscription;
  Future<LocationPermission>? _permissionRequest;
  late final StreamController<Position> _controller =
      StreamController<Position>.broadcast(onListen: _start, onCancel: _stop);

  Stream<Position> get stream => _controller.stream;

  /// Set it before a start that no tap asked for. Google's location on Android
  /// can open a window ("Location Accuracy"); the phone's own location cannot.
  bool quiet = false;

  /// Said no to that window. Google's location then gives nothing.
  bool _refused = false;

  LocationSettings get _settings =>
      defaultTargetPlatform == TargetPlatform.android
      ? AndroidSettings(
          accuracy: LocationAccuracy.high,
          // A distance filter would hide the last fix, with speed zero, when a
          // phone stops.
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 1),
          forceLocationManager: quiet || _refused,
          // Else the height is not above the sea before Android 14.
          useMSLAltitude: true,
        )
      : const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        );

  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  Future<LocationPermission> requestPermission() => _permissionRequest ??=
      _requestPermission().whenComplete(() => _permissionRequest = null);

  Future<LocationPermission> _requestPermission() async {
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.denied
        ? Geolocator.requestPermission()
        : permission;
  }

  /// Call it only when location is on and allowed. Not on Android: beside
  /// [stream] it opens Google's window a second time.
  Future<Position?> getCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          // Unlike Future.timeout, this limit also stops the GPS of the phone.
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (e) {
      debugPrint('Error getting position: $e');
      return null;
    }
  }

  bool get _usesGoogle =>
      defaultTargetPlatform == TargetPlatform.android && !quiet && !_refused;

  /// Nothing awaits this, so it must catch its own errors.
  Future<void> _start() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _controller.addError(StateError('Location services are off'));
        return;
      }
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _controller.addError(StateError('Location permission denied'));
        return;
      }

      // During the awaits the last listener may have left, or a second _start()
      // may have subscribed; going on would leave the GPS on for good.
      if (!_controller.hasListener || _subscription != null) return;

      _subscription = Geolocator.getPositionStream(locationSettings: _settings)
          .listen(
            (position) {
              // An iPhone first sends the last place it knew, however old.
              if (defaultTargetPlatform == TargetPlatform.iOS &&
                  DateTime.now().difference(position.timestamp) >
                      const Duration(seconds: 10)) {
                return;
              }
              _controller.add(position);
            },
            onError: (Object error) {
              debugPrint('Location stream error: $error');
              // After a no to the window the phone's own location still works.
              if (error is LocationServiceDisabledException && _usesGoogle) {
                _refused = true;
                return restart();
              }
              _controller.addError(error);
            },
          );
    } catch (e) {
      debugPrint('Error starting location updates: $e');
      _controller.addError(e);
    }
  }

  /// For a retry: while another screen still listens, a new listener does not
  /// fire onListen, so a stream that failed to start would stay dead.
  void restart() {
    _stop();
    if (_controller.hasListener) _start();
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
  }

  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (e) {
      debugPrint('Error opening app settings: $e');
      return false;
    }
  }

  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (e) {
      debugPrint('Error opening location settings: $e');
      return false;
    }
  }
}
