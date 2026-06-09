import 'package:url_launcher/url_launcher.dart';

/// Legal URLs (e.g. Google Play listing / in-app disclosure).
abstract final class AppLegalUrls {
  /// Public privacy policy — same URL as declared in Google Play Console.
  static const String privacyPolicy =
      'https://iiapimsprivacypolicy.blogspot.com/2026/04/iiapimsprivacypolicy.html';

  static Future<bool> openPrivacyPolicy() async {
    final Uri uri = Uri.parse(privacyPolicy);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
