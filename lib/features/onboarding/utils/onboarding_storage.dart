import 'package:shared_preferences/shared_preferences.dart';

/// Persistent flag for "user has seen onboarding". Local-only per plan D5.
class OnboardingStorage {
  OnboardingStorage._();

  static const _seenKey = 'has_seen_onboarding_v1';

  static Future<bool> hasSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_seenKey) ?? false;
  }

  static Future<void> markSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
  }
}
