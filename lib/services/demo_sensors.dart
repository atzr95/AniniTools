import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Fake readings for a simulator, which has no sensors. Only with
/// `flutter run --dart-define=DEMO=true`, never in a release build.
void startDemoSensors() {
  const codec = StandardMethodCodec();
  final random = math.Random(1);
  final clock = Stopwatch()..start();
  final buffers = ServicesBinding.instance.channelBuffers;
  String channel(String name) => 'dev.fluttercommunity.plus/sensors/$name';
  for (final name in const [
    'accelerometer',
    'user_accel',
    'gyroscope',
    'magnetometer',
    'barometer',
  ]) {
    // No tool listens to all of them.
    buffers.allowOverflow(channel(name), true);
  }
  void send(String name, List<double> values) => buffers.push(
    channel(name),
    codec.encodeSuccessEnvelope([
      ...values,
      DateTime.now().microsecondsSinceEpoch.toDouble(),
    ]),
    (_) {},
  );

  Timer.periodic(const Duration(milliseconds: 50), (_) {
    final t = clock.elapsedMilliseconds / 1000;
    double wave(double seed) =>
        (math.sin(t * .9 + seed) + math.sin(t * .37 + 3 * seed)) / 2;
    double noise() => random.nextDouble() - .5;

    // Level for 12 s of every 24.
    final tilt = math.max(0.0, math.sin(t * math.pi / 12)) * 7;
    final pitch = tilt * math.pi / 180, roll = tilt * .4 * math.pi / 180;
    send('accelerometer', [
      -9.8 * math.sin(roll),
      9.8 * math.sin(pitch),
      9.8 * math.cos(pitch),
    ]);

    final strong = t % 20 < 2 ? 4.0 : .5;
    send('user_accel', [
      noise() * strong,
      wave(2) * .8 + noise() * strong,
      noise() * strong,
    ]);
    send('gyroscope', [wave(1) * .1, wave(2) * .1, wave(3) * .1]);

    // Something magnetic comes near once every 30 s.
    final heading = (273 + 25 * math.sin(t / 6)) * math.pi / 180;
    final field = 30 + 22 * math.exp(-math.pow((t % 30 - 15) / 2, 2));
    send('magnetometer', [
      -field * math.sin(heading),
      field * math.cos(heading),
      -20 + wave(4),
    ]);
    send('barometer', [1004.8 + wave(5) * .05]);
  });
}
