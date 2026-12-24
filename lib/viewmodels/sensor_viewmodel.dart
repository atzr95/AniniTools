import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:geolocator/geolocator.dart';

import '../services/sensors/battery_service.dart';
import '../services/sensors/magnetometer_service.dart';
import '../services/sensors/gyroscope_service.dart';
import '../services/sensors/proximity_service.dart';
import '../services/sensors/pressure_service.dart';
import '../services/sensors/sound_service.dart';
import '../services/sensors/orientation_service.dart';
import '../services/sensors/accelerometer_service.dart';
import '../services/sensors/linear_acceleration_service.dart';
import '../services/sensors/location_service.dart';
import '../utils/history.dart';

/// A tool calls [initialize] once. A page that can be hidden calls [resume]
/// when it shows and [pause] when it does not. All sensors stop by themselves
/// while the app is in the background.
class SensorViewModel extends ChangeNotifier {
  SensorViewModel({
    this.updateEvery = const Duration(milliseconds: 200),
    this.without = const {},
  }) {
    // Not onShow: a phone may refuse the microphone before the app is active.
    _lifecycle = AppLifecycleListener(
      onHide: _onHide,
      onResume: () => _startAgain?.call(),
    );
  }

  final Duration updateEvery;

  /// Sensors that [resume] leaves alone.
  final Set<String> without;
  late final AppLifecycleListener _lifecycle;

  /// Set only in the background, for what ran before.
  VoidCallback? _startAgain;

  /// Only sensors that need no permission.
  static const dashboard = {
    'battery',
    'magnetic',
    'gyroscope',
    'proximity',
    'pressure',
    'orientation',
    'accelerometer',
    'linearAcceleration',
  };

  final _batteryService = BatteryService();
  final _magnetometerService = MagnetometerService();
  final _gyroscopeService = GyroscopeService();
  final _proximityService = ProximityService();
  final _pressureService = PressureService();
  final _soundService = SoundService();
  final _orientationService = OrientationService();
  final _accelerometerService = AccelerometerService();
  final _linearAccelerationService = LinearAccelerationService();
  final _locationService = LocationService();

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  StreamSubscription? _decibelSubscription,
      _pitchSubscription,
      _locationSubscription;
  Timer? _uiUpdateTimer, _gpsStaleTimer;
  bool _hasDataToUpdate = false, _disposed = false;
  bool _requestingSound = false, _requestingLocation = false;

  /// True while [resume] finds out what is allowed.
  bool _starting = false;

  int _batteryLevel = 0;
  String _batteryStatus = 'Unknown';
  bool _isCharging = false;
  double _magneticField = 0;
  double _gyroX = 0, _gyroY = 0, _gyroZ = 0, _gyroMagnitude = 0;
  bool _isNear = false;
  double _pressure = 0;
  double _decibel = -160, _pitchFrequency = 0;
  String _pitchNote = '--';
  double _pitch = 0, _roll = 0;
  double _accelX = 0, _accelY = 0, _accelZ = 0, _accelMagnitude = 0;
  double _linearAccelY = 0, _linearAccelMagnitude = 0;
  double _linearAccelPeakMagnitude = 0, _linearAccelYMax = 0;
  double _linearAccelYMin = 0;
  double _latitude = 0, _longitude = 0, _gpsSpeed = 0;
  double? _altitude;
  double _gpsAccuracy = 0;
  double? _gpsHeading;
  bool _hasLocationPermission = false,
      _isLoadingGPS = false,
      _gpsSpeedFresh = false;
  String _gpsStatus = 'Location access needed';
  bool _soundPermissionDenied = false;
  String _soundStatus = 'Enable microphone to read sound levels and pitch';

  final Map<String, bool> _sensorAvailability = {};
  final Map<String, int> _sampleVersions = {};
  final Map<String, History> _histories = {};

  late Set<String> _sensors = dashboard.difference(without);

  /// After [resume] or [startPlace]: GPS joins only if already allowed.
  bool _neverAsks = false;

  // Lets a permission or GPS wait see that pause() ended it.
  int _run = 0;

  // Static: the Sensors page and Sensor check share them until the app closes.
  static bool _soundWanted = false;
  static final _worked = <String>{};

  /// The phone tells it once per stream, so a new screen may not hear it.
  static final _absent = <String>{};

  @visibleForTesting
  static void forgetSession() {
    _soundWanted = false;
    _worked.clear();
    _absent.clear();
  }

  /// Names: magnetic, decibel, pitch, gyroscope, accelerometer,
  /// linearAcceleration, pressure, tiltPitch and tiltRoll (degrees).
  History history(String name) => _histories.putIfAbsent(name, History.new);

  int get batteryLevel => _batteryLevel;
  String get batteryStatus => _batteryStatus;
  bool get isCharging => _isCharging;
  double get magneticField => _magneticField;
  double get gyroX => _gyroX;
  double get gyroY => _gyroY;
  double get gyroZ => _gyroZ;
  double get gyroMagnitude => _gyroMagnitude;
  bool get isNear => _isNear;
  double get pressure => _pressure;
  double get decibel => _decibel;
  double get pitchFrequency => _pitchFrequency;
  String get pitchNote => _pitchNote;
  double get pitch => _pitch;
  double get roll => _roll;
  double get accelX => _accelX;
  double get accelY => _accelY;
  double get accelZ => _accelZ;
  double get accelMagnitude => _accelMagnitude;
  double get linearAccelY => _linearAccelY;
  double get linearAccelMagnitude => _linearAccelMagnitude;

  /// Extremes since the last UI update, which can hold more than one reading.
  double get linearAccelPeakMagnitude => _linearAccelPeakMagnitude;
  double get linearAccelYMax => _linearAccelYMax;
  double get linearAccelYMin => _linearAccelYMin;
  double get latitude => _latitude;
  double get longitude => _longitude;

  /// From GPS, in meters. Null when the last fix had no height.
  double? get altitude => _altitude;
  double get gpsSpeed => _gpsSpeed;
  double get gpsSpeedKmh => _gpsSpeed * 3.6;
  bool get gpsSpeedFresh => _gpsSpeedFresh;

  /// Meters. 0 when not known.
  double get gpsAccuracy => _gpsAccuracy;

  /// Below 0.7 m/s it can be GPS noise on a phone that stands still.
  bool get isMoving => gpsSpeedFresh && gpsSpeed >= .7;

  /// Direction of travel in degrees from north. Null while it stands still.
  double? get gpsHeading => isMoving ? _gpsHeading : null;
  bool get hasLocationPermission => _hasLocationPermission;
  bool get isLoadingGPS => _isLoadingGPS || _starting;
  String get gpsStatus => _gpsStatus;
  bool get soundPermissionDenied => _soundPermissionDenied;
  String get soundStatus => _soundStatus;
  bool get isRequestingSound => _requestingSound || _starting && _soundWanted;

  bool isSensorAvailable(String name) => _sensorAvailability[name] ?? false;

  /// Before the first reading both this and [isSensorAvailable] are false.
  bool isSensorMissing(String name) =>
      !(_sensorAvailability[name] ?? !_absent.contains(name));

  /// Since the app started, on any screen.
  bool hasWorked(String name) => _worked.contains(name);

  /// A new version is a new measurement; screen redraws never advance it.
  int sampleVersion(String name) => _sampleVersions[name] ?? 0;

  /// The last values stay.
  void pause() {
    _run++;
    _startAgain = null;
    _requestingSound = _requestingLocation = false;
    _isLoadingGPS = _starting = false;
    _cancelAll();
  }

  /// Must not show a permission prompt: GPS joins only if already allowed, the
  /// microphone only if the person turned it on since the app started.
  Future<void> resume() {
    _neverAsks = true;
    return _restart(location: true, sound: _soundWanted);
  }

  /// GPS alone, for a tool that also works without it: no permission prompt
  /// before [retryLocationPermission].
  Future<void> startPlace() {
    _neverAsks = true;
    _sensors = const {};
    return _restart(location: true, sound: false);
  }

  void _onHide() {
    if (_uiUpdateTimer == null) return;
    final location = _neverAsks || _sensors.contains('gps');
    final sound = _requestingSound || _decibelSubscription != null;
    pause();
    _startAgain = () {
      _startAgain = null;
      _restart(location: location, sound: sound);
    };
  }

  Future<void> _restart({required bool location, required bool sound}) async {
    if (_disposed) return;
    final run = _run, sensors = _sensors;
    _starting = location;
    final started = initialize(sensors: sensors.difference({'gps', 'sound'}));
    _sensors = sensors;
    await started;
    if (_disposed || run != _run) return;
    await Future.wait([
      if (location) _startLocationIfAllowed(),
      if (sound)
        _startSound(keepReading: true)
      else if (_soundPermissionDenied)
        _startSoundIfAllowed(),
    ]);
  }

  /// The person may come back from the settings of the phone.
  Future<void> _startSoundIfAllowed() async {
    final run = _run;
    final allowed = await _soundService.isAllowed();
    if (allowed && !_disposed && run == _run) await _startSound();
  }

  Future<void> _startLocationIfAllowed() async {
    final run = _run;
    var permission = LocationPermission.denied;
    try {
      permission = await _locationService.checkPermission();
    } catch (error) {
      debugPrint('Location permission check failed: $error');
    }
    if (_disposed || run != _run) return;
    _starting = false;
    _hasDataToUpdate = true;
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      await _startLocation(keepReading: true);
    }
  }

  Future<void> initialize({Set<String> sensors = dashboard}) async {
    _sensors = sensors;
    _uiUpdateTimer ??= Timer.periodic(updateEvery, (_) {
      if (_hasDataToUpdate && !_disposed) {
        _hasDataToUpdate = false;
        notifyListeners();
        // Listeners have read this window's extremes; start the next one.
        _linearAccelPeakMagnitude = _linearAccelMagnitude;
        _linearAccelYMax = _linearAccelYMin = _linearAccelY;
      }
    });
    if (sensors.contains('battery')) {
      _subscriptions.add(
        _batteryService.stream.listen((info) {
          _batteryLevel = info.level;
          _batteryStatus = info.state;
          _isCharging = info.isCharging;
          _received('battery');
        }, onError: (Object error) => _unavailable('battery', error)),
      );
    }
    if (sensors.contains('magnetic')) {
      _subscriptions.add(
        _magnetometerService.stream.listen((field) {
          _magneticField = field;
          history('magnetic').add(field);
          _received('magnetic');
        }, onError: (Object error) => _unavailable('magnetic', error)),
      );
    }
    if (sensors.contains('gyroscope')) {
      _subscriptions.add(
        _gyroscopeService.stream.listen((data) {
          _gyroX = data.x;
          _gyroY = data.y;
          _gyroZ = data.z;
          _gyroMagnitude = data.magnitude;
          history('gyroscope').add(data.magnitude);
          _received('gyroscope');
        }, onError: (Object error) => _unavailable('gyroscope', error)),
      );
    }
    if (sensors.contains('proximity')) {
      _subscriptions.add(
        _proximityService.stream.listen((near) {
          _isNear = near;
          _received('proximity');
        }, onError: (Object error) => _unavailable('proximity', error)),
      );
    }
    if (sensors.contains('pressure')) {
      _subscriptions.add(
        _pressureService.stream.listen((pressure) {
          _pressure = pressure;
          history('pressure').add(pressure);
          _received('pressure');
        }, onError: (Object error) => _unavailable('pressure', error)),
      );
    }
    if (sensors.contains('orientation')) {
      _subscriptions.add(
        _orientationService.stream.listen((data) {
          _pitch = data.pitch;
          _roll = data.roll;
          history('tiltPitch').add(data.pitch * 180 / math.pi);
          history('tiltRoll').add(data.roll * 180 / math.pi);
          _received('orientation');
        }, onError: (Object error) => _unavailable('orientation', error)),
      );
    }
    if (sensors.contains('accelerometer')) {
      _subscriptions.add(
        _accelerometerService.stream.listen((data) {
          _accelX = data.x;
          _accelY = data.y;
          _accelZ = data.z;
          _accelMagnitude = data.magnitude;
          history('accelerometer').add(data.magnitude);
          _received('accelerometer');
        }, onError: (Object error) => _unavailable('accelerometer', error)),
      );
    }
    if (sensors.contains('linearAcceleration')) {
      _subscriptions.add(
        _linearAccelerationService.stream.listen(
          (data) {
            _linearAccelY = data.y;
            _linearAccelMagnitude = data.magnitude;
            history('linearAcceleration').add(data.magnitude);
            if (data.magnitude > _linearAccelPeakMagnitude) {
              _linearAccelPeakMagnitude = data.magnitude;
            }
            if (data.y > _linearAccelYMax) _linearAccelYMax = data.y;
            if (data.y < _linearAccelYMin) _linearAccelYMin = data.y;
            _received('linearAcceleration');
          },
          onError: (Object error) => _unavailable('linearAcceleration', error),
        ),
      );
    }
    await Future.wait([
      if (sensors.contains('gps')) retryLocationPermission(),
      if (sensors.contains('sound')) _startSound(),
    ]);
  }

  void _received(String name) {
    if (name == 'sound') _requestingSound = false;
    _worked.add(name);
    _absent.remove(name);
    _sensorAvailability[name] = true;
    _sampleVersions[name] = sampleVersion(name) + 1;
    _hasDataToUpdate = true;
  }

  void _unavailable(String name, Object error) {
    _sensorAvailability[name] = false;
    if (name == 'sound') {
      _requestingSound = false;
      _soundStatus = 'Microphone unavailable. Try again or open settings.';
    } else if (name != 'gps') {
      _absent.add(name);
    }
    _hasDataToUpdate = true;
    debugPrint('$name unavailable: $error');
  }

  Future<void> retryLocationPermission() => _startLocation();

  /// [keepReading] leaves the last position on screen until a new one comes.
  Future<void> _startLocation({bool keepReading = false}) async {
    if (_requestingLocation || _disposed) return;
    final run = _run;
    bool ended() => _disposed || run != _run;
    var waits = false;
    _requestingLocation = true;
    _isLoadingGPS = true;
    _gpsStatus = 'Acquiring GPS signal...';
    if (!keepReading) _sensorAvailability['gps'] = false;
    _gpsSpeedFresh = false;
    _gpsStaleTimer?.cancel();
    _hasDataToUpdate = true;
    try {
      await _locationSubscription?.cancel();
      _locationSubscription = null;
      final permission = await _locationService.requestPermission();
      if (ended()) return;
      _hasLocationPermission =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
      if (!_hasLocationPermission) {
        _gpsStatus = 'Location access needed';
        return;
      }
      if (!await _locationService.isLocationServiceEnabled()) {
        _gpsStatus = 'Phone location is off';
        _sensorAvailability['gps'] = false;
        return;
      }
      if (ended()) return;
      _locationService.quiet = keepReading;
      _locationSubscription = _locationService.stream.listen(
        _onPosition,
        onError: (Object error) {
          _unavailable('gps', error);
          _gpsStaleTimer?.cancel();
          _gpsSpeedFresh = false;
          _isLoadingGPS = false;
          _gpsStatus = 'Location unavailable. Try again.';
        },
      );
      _locationService.restart();
      if (defaultTargetPlatform == TargetPlatform.android) {
        waits = true;
        _gpsStaleTimer = Timer(const Duration(seconds: 10), () {
          _isLoadingGPS = false;
          _gpsStatus = 'No GPS signal. Try again.';
          _hasDataToUpdate = true;
        });
        return;
      }
      // After the subscribe, so a stream fix counts even if this request fails.
      final version = sampleVersion('gps');
      final position = await _locationService.getCurrentPosition();
      if (ended()) return;
      if (sampleVersion('gps') == version) {
        if (position != null) {
          _onPosition(position);
        } else {
          _gpsStatus = 'No GPS signal. Try again.';
        }
      }
    } catch (error) {
      if (ended()) return;
      _unavailable('gps', error);
      _gpsStatus = 'Location unavailable. Try again.';
    } finally {
      if (!ended()) {
        _requestingLocation = false;
        _isLoadingGPS = waits;
        _hasDataToUpdate = true;
      }
    }
  }

  void _onPosition(Position position) {
    if (_disposed) return;
    _latitude = position.latitude;
    _longitude = position.longitude;
    _altitude = position.hasAltitude ? position.altitude : null;
    _gpsSpeedFresh = position.hasSpeed && position.speed >= 0;
    _gpsSpeed = _gpsSpeedFresh ? position.speed : 0;
    _gpsAccuracy = math.max(position.accuracy, 0);
    // iOS gives -1 without a heading, Android gives 0 and no accuracy for it.
    _gpsHeading =
        position.heading < 0 ||
            position.heading == 0 && position.headingAccuracy == 0
        ? null
        : position.heading;
    _isLoadingGPS = false;
    _gpsStatus = position.accuracy < 10 ? 'Excellent GPS' : 'GPS Ready';
    _received('gps');
    _gpsStaleTimer?.cancel();
    _gpsStaleTimer = Timer(const Duration(seconds: 5), () {
      _gpsSpeedFresh = false;
      _gpsStatus = 'Location reading is old. Try again.';
      _hasDataToUpdate = true;
    });
  }

  Future<void> retrySoundMonitoring() => _startSound();

  /// [keepReading] leaves the last level on screen until a new one comes.
  Future<void> _startSound({bool keepReading = false}) async {
    if (_requestingSound || _disposed) return;
    final run = _run;
    bool ended() => _disposed || run != _run;
    // A tool that always uses the microphone does not turn it on elsewhere.
    if (!_sensors.contains('sound')) _soundWanted = true;
    _requestingSound = true;
    _soundStatus = 'Starting microphone...';
    _hasDataToUpdate = true;
    try {
      final granted = await _soundService.requestPermission();
      if (ended()) return;
      _soundPermissionDenied = !granted;
      if (!granted) {
        _soundWanted = false;
        _soundStatus =
            'Microphone access needed. Allow access in app settings.';
        _sensorAvailability['sound'] = false;
        return;
      }
      _decibelSubscription?.cancel();
      _pitchSubscription?.cancel();
      if (!keepReading) _sensorAvailability['sound'] = false;
      _decibelSubscription = _soundService.decibelStream.listen((db) {
        _decibel = db;
        _soundStatus = 'Microphone ready';
        history('decibel').add(db);
        _received('sound');
      }, onError: (Object error) => _unavailable('sound', error));
      _pitchSubscription = _soundService.pitchStream.listen((data) {
        _pitchFrequency = data.frequency;
        _pitchNote = data.noteName;
        history(
          'pitch',
        ).add(data.frequency > 0 ? data.frequency : History.none);
        _sampleVersions['pitch'] = sampleVersion('pitch') + 1;
        _hasDataToUpdate = true;
      }, onError: (Object error) => _unavailable('sound', error));
      await _soundService.startMonitoring();
    } catch (error) {
      if (!ended()) _unavailable('sound', error);
    } finally {
      if (!ended() && _soundPermissionDenied) _requestingSound = false;
      _hasDataToUpdate = true;
    }
  }

  Future<bool> openAppSettings() => _locationService.openAppSettings();
  Future<bool> openLocationSettings() =>
      _locationService.openLocationSettings();

  @override
  void dispose() {
    _disposed = true;
    _lifecycle.dispose();
    _cancelAll();
    super.dispose();
  }

  void _cancelAll() {
    _uiUpdateTimer?.cancel();
    _uiUpdateTimer = null;
    _gpsStaleTimer?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _decibelSubscription?.cancel();
    _pitchSubscription?.cancel();
    _locationSubscription?.cancel();
    _decibelSubscription = _pitchSubscription = _locationSubscription = null;
  }
}
