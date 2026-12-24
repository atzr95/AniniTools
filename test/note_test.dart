import 'dart:math' as math;

import 'package:aninitools/views/tools/note.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  double hertz(double cents) => 440 * math.pow(2, cents / 1200).toDouble();
  String full(Note? note) => note == null ? '' : '${note.name}${note.octave}';

  test('a tone gives its nearest note and the cents from it', () {
    for (final (frequency, name, cents) in [
      (440.0, 'A4', 0.0),
      (hertz(2), 'A4', 2.0),
      (hertz(-23), 'A4', -23.0),
      (hertz(49), 'A4', 49.0),
      (hertz(51), 'A#4', -49.0),
      (246.94, 'B3', 0.0),
      (261.63, 'C4', 0.0),
      (82.41, 'E2', 0.0),
      (3951.07, 'B7', 0.0),
    ]) {
      final note = noteOf(frequency);
      expect(full(note), name, reason: '$frequency');
      expect(note.cents, closeTo(cents, .1), reason: '$frequency');
    }
    expect(noteOf(450).exact, closeTo(440, 1e-9));
  });

  test('the word agrees with the cents on screen', () {
    expect(isInTune(5.4), isTrue);
    expect(formatCents(5.4), '+5 cents');
    expect(isInTune(-5.6), isFalse);
    expect(formatCents(-5.6), '−6 cents');
    expect(formatCents(-.3), '0 cents');
    expect(formatCents(1), '+1 cent');
  });

  test('the needle never shows a note between two tones', () {
    final follower = NoteFollower(), seen = <String>[];
    void hear(double frequency, int times) {
      for (var i = 0; i < times; i++) {
        follower.add(frequency);
        final name = full(follower.note);
        if (seen.isEmpty || seen.last != name) seen.add(name);
      }
    }

    hear(329.63, 20);
    // The start of the next tone gives some wrong readings.
    hear(392, 2);
    hear(880, 1);
    hear(440, 20);
    // One lost reading is not silence.
    hear(0, 1);
    hear(440, 5);
    hear(0, 3);
    expect(seen, ['', 'E4', 'A4', '']);
  });

  test('noise around a note moves the needle only a little', () {
    final follower = NoteFollower();
    for (var i = 0; i < 40; i++) {
      follower.add(hertz(10 + (i.isEven ? 4 : -4)));
    }
    expect(follower.note!.cents, closeTo(10, 1));
  });
}
