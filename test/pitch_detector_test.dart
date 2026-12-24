import 'dart:math' as math;

import 'package:aninitools/services/pitch_detector.dart';
import 'package:flutter_test/flutter_test.dart';

const _rate = 44100;

/// A tone of [hertz]; [overtones] are the strengths of 1x, 2x, 3x... of it.
List<double> _tone(
  double hertz, {
  List<double> overtones = const [1],
  double volume = .2,
}) => [
  for (var i = 0; i < pitchSamples; i++)
    volume *
        [
          for (final (n, strength) in overtones.indexed)
            strength * math.sin(2 * math.pi * hertz * (n + 1) * i / _rate + n),
        ].fold(0.0, (a, b) => a + b),
];

double _cents(double heard, double played) =>
    1200 * math.log(heard / played) / math.ln2;

void main() {
  test('hears every guitar string and higher notes within 2 cents', () {
    const notes = [82.41, 110.0, 146.83, 196.0, 246.94, 329.63, 440.0, 880.0];
    for (final hertz in notes) {
      final heard = detectPitch(_tone(hertz), _rate);
      expect(heard, isNotNull, reason: '$hertz Hz');
      expect(_cents(heard!, hertz), closeTo(0, 2), reason: '$hertz Hz');
    }
  });

  test('tells a string that is 10 cents low', () {
    final played = 110 * math.pow(2, -10 / 1200).toDouble();
    expect(_cents(detectPitch(_tone(played), _rate)!, 110), closeTo(-10, 2));
  });

  test('hears the note, not a louder overtone', () {
    final heard = detectPitch(
      _tone(82.41, overtones: [.3, 1, .6, .4], volume: .1),
      _rate,
    );
    expect(_cents(heard!, 82.41), closeTo(0, 5));
  });

  test('silence and noise are no tone', () {
    final random = math.Random(1);
    expect(detectPitch(List.filled(pitchSamples, 0), _rate), isNull);
    for (var round = 0; round < 20; round++) {
      final noise = [
        for (var i = 0; i < pitchSamples; i++) random.nextDouble() * .4 - .2,
      ];
      expect(detectPitch(noise, _rate), isNull);
    }
  });
}
