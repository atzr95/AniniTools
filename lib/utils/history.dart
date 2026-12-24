import 'dart:math' as math;

/// Add only new measurements, never on a redraw.
class History {
  static const window = Duration(seconds: 60);

  /// Measured, but nothing there, such as no tone. A chart breaks its line here.
  static const none = double.nan;

  final List<({DateTime time, double value})> samples = [];

  Iterable<double> get _values =>
      samples.map((sample) => sample.value).where((value) => !value.isNaN);

  bool get isEmpty => _values.isEmpty;

  /// [max] and [min] throw when [isEmpty].
  double get max => _values.reduce(math.max);
  double get min => _values.reduce(math.min);

  void add(double value, [DateTime? at]) {
    final time = at ?? DateTime.now();
    samples.add((time: time, value: value));
    final oldest = time.subtract(window);
    final keep = samples.indexWhere((sample) => !sample.time.isBefore(oldest));
    if (keep > 0) samples.removeRange(0, keep);
  }

  void clear() => samples.clear();
}
