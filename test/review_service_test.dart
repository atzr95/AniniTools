import 'package:aninitools/services/review_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 22);
  int daysAgo(int days) =>
      now.subtract(Duration(days: days)).millisecondsSinceEpoch;

  test('the rating prompt waits for sessions, install age and cooldown', () {
    bool due({int sessions = 5, int? first, int? asked}) => ReviewService.due(
      sessions: sessions,
      firstLaunchMs: first,
      lastAskedMs: asked,
      now: now,
    );

    expect(due(first: daysAgo(3)), isTrue);
    expect(due(sessions: 4, first: daysAgo(30)), isFalse);
    expect(due(first: daysAgo(2)), isFalse);
    expect(due(first: null), isFalse);
    expect(due(first: daysAgo(100), asked: daysAgo(89)), isFalse);
    expect(due(first: daysAgo(100), asked: daysAgo(90)), isTrue);
  });
}
