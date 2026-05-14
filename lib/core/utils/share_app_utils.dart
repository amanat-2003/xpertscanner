import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Helpers for app-level sharing actions (Rate App, Share This App, Open Dev
/// Profile). Centralised here so the Settings page contains no inline URLs.
class ShareAppUtils {
  ShareAppUtils._();

  /// Android package name (matches the Play Store listing once published).
  static const String _androidPackageName = 'com.anamiapps.xpertscanner';

  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=$_androidPackageName';

  /// Open the Play Store listing for the app. Falls back gracefully when no
  /// store handler is available (e.g., emulator without Play Services).
  static Future<bool> openStoreListing() async {
    final uri = Uri.parse(_playStoreUrl);
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  /// Trigger the system share sheet with an inviting message + Play link.
  static Future<void> shareThisApp() async {
    HapticFeedback.lightImpact();
    const message =
        'I\'ve been using XpertScanner — a clean, fast document scanner. '
        'Try it: $_playStoreUrl';
    await Share.share(message, subject: 'XpertScanner');
  }

  /// Open an arbitrary URL in the user's external browser.
  static Future<bool> openExternalUrl(String url) async {
    try {
      return await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
