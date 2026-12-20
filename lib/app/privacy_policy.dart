import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// The privacy policy, hosted on Firebase Hosting from hosting/privacy.html.
final privacyPolicyUrl = Uri.https('beat-the-scroll-7d0f9.web.app', '/privacy');

/// Opens the privacy policy in the browser, or shows its address if the
/// phone has no browser.
Future<void> openPrivacyPolicy(BuildContext context) async {
  try {
    if (await launchUrl(privacyPolicyUrl)) return;
  } on PlatformException {
    // Some devices have no available browser.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('See ${privacyPolicyUrl.host}/privacy')),
    );
  }
}

/// A "Privacy policy" text button, for the sign-in screens.
class PrivacyPolicyLink extends StatelessWidget {
  const PrivacyPolicyLink({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => openPrivacyPolicy(context),
      child: Text(
        'Privacy policy',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
