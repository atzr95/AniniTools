import 'package:aninitools/utils/history.dart';
import 'package:aninitools/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each ring or bar is the highest reading of its own time', () {
    final start = DateTime.utc(2026);
    final history = History();
    for (final (second, value) in [
      (0, 1.0), (1, 4.0), (2, 2.0), // the first three seconds
      (9, 3.0), (10, History.none), (11, 5.0),
      (12, .5),
    ]) {
      history.add(value, start.add(Duration(seconds: second)));
    }
    List<double?> peaks(int count) =>
        peaksOf(history, every: const Duration(seconds: 3), count: count);
    // The time that runs now comes first; a pause stays empty.
    expect(peaks(5), [.5, 5, null, null, 4]);
    expect(peaks(2), [.5, 5]);
    expect(peaksOf(History(), every: const Duration(seconds: 3), count: 2), [
      null,
      null,
    ]);
  });

  testWidgets('an instrument wakes up once, with its first reading', (
    tester,
  ) async {
    var awake = -1.0;
    Future<void> show({required bool ready}) => tester.pumpWidget(
      WakeUp(
        ready: ready,
        builder: (value) {
          awake = value;
          return const SizedBox();
        },
      ),
    );
    await show(ready: false);
    await tester.pump(const Duration(seconds: 2));
    expect(awake, 0);
    await show(ready: true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(awake, inExclusiveRange(0, 1));
    await tester.pump(const Duration(seconds: 1));
    expect(awake, 1);
    // A pause in the readings does not start it again.
    await show(ready: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(awake, 1);
  });
}
