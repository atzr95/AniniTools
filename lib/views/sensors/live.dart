import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/sensor_viewmodel.dart';

class Live extends StatelessWidget {
  const Live(this.sensors, this.builder, {super.key});

  /// Names as in SensorViewModel.
  final List<String> sensors;
  final Widget Function(BuildContext context, SensorViewModel model) builder;

  @override
  Widget build(BuildContext context) => Selector<SensorViewModel, List<Object>>(
    selector: (_, model) => [
      for (final name in sensors) ...[
        model.sampleVersion(name),
        model.isSensorAvailable(name),
        model.isSensorMissing(name),
      ],
      model.isRequestingSound,
      model.soundStatus,
      model.isLoadingGPS,
      model.hasLocationPermission,
      model.gpsStatus,
      model.gpsSpeedFresh,
    ],
    builder: (context, _, _) =>
        builder(context, context.read<SensorViewModel>()),
  );
}

/// Works: a reading came from it, not that the number is exact. Off: not
/// allowed, or location is off on the phone. Waiting: no reading yet.
enum SensorState { works, off, waiting, missing }

/// In the order of the rows of Sensor check.
const checkedSensors = [
  'battery',
  'magnetic',
  'sound',
  'gps',
  'accelerometer',
  'orientation',
  'gyroscope',
  'proximity',
  'pressure',
];

extension SensorStates on SensorViewModel {
  bool get isSoundOff => !isSensorAvailable('sound') && !isRequestingSound;

  bool get isLocationServiceOff => gpsStatus == 'Phone location is off';

  bool get isLocationOff =>
      !isSensorAvailable('gps') &&
      !isLoadingGPS &&
      (!hasLocationPermission || isLocationServiceOff);

  /// The last fix is some seconds old. Its place may still be right.
  bool get isLocationOld =>
      isSensorAvailable('gps') &&
      gpsStatus.startsWith('Location reading is old');

  bool get isAccurate => gpsAccuracy > 0 && gpsAccuracy <= 10;
  String get accuracyWord => gpsAccuracy == 0
      ? 'Accuracy not known'
      : isAccurate
      ? 'Accurate'
      : gpsAccuracy <= 30
      ? 'Fair'
      : 'Rough';

  SensorState stateOf(String sensor) {
    if (sensor == 'sound' && isSoundOff || sensor == 'gps' && isLocationOff) {
      return SensorState.off;
    }
    if (isSensorAvailable(sensor)) return SensorState.works;
    // These two are not available before the person allows them.
    if (sensor == 'sound' || sensor == 'gps') return SensorState.waiting;
    if (isSensorMissing(sensor)) return SensorState.missing;
    return hasWorked(sensor) ? SensorState.works : SensorState.waiting;
  }

  int countOf(SensorState state) =>
      checkedSensors.where((sensor) => stateOf(sensor) == state).length;

  /// "8 of 9": how many work, of those the phone has. Only "6" while this
  /// screen leaves a sensor alone that Sensor check did not test yet.
  String get worksOf {
    final works = countOf(SensorState.works);
    return without.every(hasWorked)
        ? '$works of ${checkedSensors.length - countOf(SensorState.missing)}'
        : '$works';
  }
}
