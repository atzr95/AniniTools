import 'dart:math' as math;

import '../../services/sensors/sound_service.dart';

/// 100 cents is the step to the next note, below zero is too low. [exact] is
/// the frequency of the note itself in Hz.
typedef Note = ({String name, int octave, double cents, double exact});

/// [frequency] is in Hz, with A4 = 440 Hz.
Note noteOf(double frequency) {
  final steps = _stepsOf(frequency);
  return _note(steps.round(), 100 * (steps - steps.round()));
}

/// Half steps from A4.
double _stepsOf(double frequency) => 12 * math.log(frequency / 440) / math.ln2;

Note _note(int step, double cents) {
  final exact = 440 * math.pow(2, step / 12).toDouble();
  // Such as "C#5".
  final text = SoundService.frequencyToNote(exact);
  final digits = text.indexOf(RegExp(r'\d'));
  return (
    name: text.substring(0, digits),
    octave: int.parse(text.substring(digits)),
    cents: cents,
    exact: exact,
  );
}

/// Within 5 cents, as shown without decimals.
bool isInTune(double cents) => cents.round().abs() <= 5;

String formatCents(double cents) {
  final whole = cents.round();
  final sign = whole > 0
      ? '+'
      : whole < 0
      ? '−'
      : '';
  return '$sign${whole.abs()} ${whole.abs() == 1 ? 'cent' : 'cents'}';
}

/// Smooths only inside one note, so it never slides over the notes between two
/// tones. A new note, or silence, counts after three readings in a row.
class NoteFollower {
  static const _smoothing = .3, _sure = 3;

  int? _step, _next;
  int _seen = 0;
  double _cents = 0;

  /// Null while there is no tone.
  Note? get note => _step == null ? null : _note(_step!, _cents);

  /// Takes one reading in Hz, 0 for no tone. True when the note changed.
  bool add(double frequency) {
    final steps = frequency > 0 ? _stepsOf(frequency) : null;
    final step = steps?.round();
    final cents = steps == null ? 0.0 : 100 * (steps - step!);
    if (step == _step) {
      _seen = 0;
      _cents += (cents - _cents) * _smoothing;
      return false;
    }
    _seen = step == _next ? _seen + 1 : 1;
    _next = step;
    if (_seen < _sure) return false;
    _seen = 0;
    _step = step;
    _cents = cents;
    return true;
  }
}
