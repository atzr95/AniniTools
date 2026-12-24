import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReviewService {
  static const _kSessions = 'review_session_count';
  static const _kFirstLaunch = 'review_first_launch_at';
  static const _kLastAsked = 'review_last_asked_at';

  static const minSessions = 5;
  static const minDaysInstalled = 3;
  static const cooldownDays = 90;

  static bool due({
    required int sessions,
    required int? firstLaunchMs,
    required int? lastAskedMs,
    required DateTime now,
  }) {
    int daysSince(int ms) =>
        now.difference(DateTime.fromMillisecondsSinceEpoch(ms)).inDays;
    if (sessions < minSessions || firstLaunchMs == null) return false;
    if (daysSince(firstLaunchMs) < minDaysInstalled) return false;
    return lastAskedMs == null || daysSince(lastAskedMs) >= cooldownDays;
  }

  static Future<void> recordSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kSessions, (prefs.getInt(_kSessions) ?? 0) + 1);
      if (prefs.getInt(_kFirstLaunch) == null) {
        await prefs.setInt(
          _kFirstLaunch,
          DateTime.now().millisecondsSinceEpoch,
        );
      }
    } catch (e) {
      debugPrint('ReviewService.recordSession failed: $e');
    }
  }

  /// Release builds only, so tests and screenshot runs never get the sheet.
  static Future<void> maybeRequestReview() async {
    if (!kReleaseMode) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      if (!due(
        sessions: prefs.getInt(_kSessions) ?? 0,
        firstLaunchMs: prefs.getInt(_kFirstLaunch),
        lastAskedMs: prefs.getInt(_kLastAsked),
        now: now,
      )) {
        return;
      }
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      await prefs.setInt(_kLastAsked, now.millisecondsSinceEpoch);
      await review.requestReview();
    } catch (e) {
      debugPrint('ReviewService.maybeRequestReview failed: $e');
    }
  }
}
