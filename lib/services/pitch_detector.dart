import 'dart:math' as math;
import 'dart:typed_data';

/// Hz, or null without a clear tone. [samples] are -1 to 1, at least
/// [pitchSamples] of them. YIN method, so a louder overtone does not fool it.
double? detectPitch(List<double> samples, int sampleRate) {
  final start = samples.length - pitchSamples;
  final x = Float64List.fromList(samples.sublist(start));

  var power = 0.0;
  for (final value in x) {
    power += value * value;
  }
  if (math.sqrt(power / x.length) < _quiet) return null;

  // `next` is the difference from the sound `lag` samples later, over the
  // average so far: near 0 where it repeats, about 1 where it does not.
  final shortest = sampleRate ~/ 4000;
  final longest = math.min(sampleRate ~/ 60, _maxLag);
  var sum = 0.0, before = 1.0, here = 1.0;
  for (var lag = 1; lag <= longest; lag++) {
    var total = 0.0;
    // Every fourth sample is enough, in a quarter of the time.
    for (var i = 0; i < _window; i += 4) {
      final delta = x[i] - x[i + lag];
      total += delta * delta;
    }
    sum += total;
    final next = sum == 0 ? 1.0 : total * lag / sum;
    // The first clear dip is over: its lowest point was one step ago.
    if (lag > shortest && here < _clear && here <= before && next > here) {
      // The true low point lies between samples: fit a parabola through three.
      final shift = (before - next) / (2 * (before - 2 * here + next));
      return sampleRate / (lag - 1 + shift);
    }
    before = here;
    here = next;
  }
  return null;
}

/// 63 ms at 44.1 kHz.
const pitchSamples = _window + _maxLag;

const _window = 2048;
const _maxLag = 740;

/// Below this level the room counts as silent, about -46 dBFS.
const _quiet = .005;

/// The most a sound may differ from its repeat and still count as a tone.
const _clear = .15;
