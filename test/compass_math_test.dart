import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:aninitools/services/sensors/orientation_service.dart';
import 'package:aninitools/viewmodels/compass_viewmodel.dart';

void main() {
  test('the heading stays right when the phone is tilted', () {
    // Turns a direction on the Earth (east, north, up) into the phone's axes.
    (double, double, double) onPhone(
      (double, double, double) earth, {
      required double heading,
      required double pitch,
      required double roll,
    }) {
      final (e, n, u) = earth;
      final (ch, sh) = (math.cos(heading), math.sin(heading));
      final (cp, sp) = (math.cos(pitch), math.sin(pitch));
      final (cr, sr) = (math.cos(roll), math.sin(roll));
      final right = e * ch - n * sh, ahead = e * sh + n * ch;
      final top = ahead * cp + u * sp, out = u * cp - ahead * sp;
      return (right * cr - out * sr, top, right * sr + out * cr);
    }

    // East, north and up in µT: Malaysia (almost level) and Europe (steep).
    for (final field in [(0.0, 41.0, 5.0), (0.0, 20.0, -45.0)]) {
      for (var heading = 0; heading < 360; heading += 40) {
        for (final pitch in [-60, -20, 0, 20, 45, 70]) {
          for (final roll in [-50, 0, 30]) {
            (double, double, double) turned((double, double, double) earth) =>
                onPhone(
                  earth,
                  heading: heading * math.pi / 180,
                  pitch: pitch * math.pi / 180,
                  roll: roll * math.pi / 180,
                );
            final error = CompassViewModel.normalizeAngleDiff(
              OrientationService.headingOf(turned((0, 0, 9.8)), turned(field)) -
                  heading,
            );
            expect(
              error,
              closeTo(0, 1e-6),
              reason: 'heading $heading, pitch $pitch, roll $roll',
            );
          }
        }
      }
    }
  });

  test('normalizeAngle wraps into 0-360', () {
    expect(CompassViewModel.normalizeAngle(0), 0);
    expect(CompassViewModel.normalizeAngle(359.9), closeTo(359.9, 1e-9));
    expect(CompassViewModel.normalizeAngle(360), 0);
    expect(CompassViewModel.normalizeAngle(370), closeTo(10, 1e-9));
    expect(CompassViewModel.normalizeAngle(-10), closeTo(350, 1e-9));
    expect(CompassViewModel.normalizeAngle(-370), closeTo(350, 1e-9));
  });

  test('normalizeAngleDiff takes the short way across the 0/360 seam', () {
    expect(CompassViewModel.normalizeAngleDiff(0), 0);
    expect(CompassViewModel.normalizeAngleDiff(10), closeTo(10, 1e-9));
    expect(CompassViewModel.normalizeAngleDiff(-10), closeTo(-10, 1e-9));
    expect(CompassViewModel.normalizeAngleDiff(190), closeTo(-170, 1e-9));
    expect(CompassViewModel.normalizeAngleDiff(-190), closeTo(170, 1e-9));
    expect(CompassViewModel.normalizeAngleDiff(350), closeTo(-10, 1e-9));
    expect(CompassViewModel.normalizeAngleDiff(180), closeTo(180, 1e-9));
    expect(CompassViewModel.normalizeAngleDiff(-180), closeTo(-180, 1e-9));
  });

  test('normalizeAngleDiff keeps the positive half turn at exactly 180', () {
    // Or the smoothing filter flips direction there.
    // `(diff + 540) % 360 - 180` gets this wrong.
    expect(
      CompassViewModel.normalizeAngleDiff(179.999),
      closeTo(179.999, 1e-9),
    );
    expect(CompassViewModel.normalizeAngleDiff(180), closeTo(180, 1e-9));
    expect(
      CompassViewModel.normalizeAngleDiff(180.001),
      closeTo(-179.999, 1e-9),
    );
  });

  test('directionIndex buckets 45 degrees wide, centred on the cardinals', () {
    expect(CompassViewModel.directionIndex(0), 0); // N
    expect(CompassViewModel.directionIndex(22.4), 0); // still N
    expect(CompassViewModel.directionIndex(22.5), 1); // NE
    expect(CompassViewModel.directionIndex(67.5), 2); // E
    expect(CompassViewModel.directionIndex(112.5), 3); // SE
    expect(CompassViewModel.directionIndex(157.5), 4); // S
    expect(CompassViewModel.directionIndex(202.5), 5); // SW
    expect(CompassViewModel.directionIndex(247.5), 6); // W
    expect(CompassViewModel.directionIndex(292.5), 7); // NW
    expect(CompassViewModel.directionIndex(337.4), 7); // still NW
    expect(CompassViewModel.directionIndex(337.5), 0); // wraps back to N
    expect(CompassViewModel.directionIndex(359.9), 0);
  });
}
