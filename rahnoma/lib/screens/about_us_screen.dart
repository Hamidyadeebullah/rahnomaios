import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart'; // Added for dynamic version
import '../i18n/app_localizations.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({Key? key}) : super(key: key);

  // Helper function to open email or website
  Future<void> _launchUrl(String urlString) async {
    final Uri url = Uri.parse(urlString);
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        debugPrint('Could not launch $url');
      }
    } catch (e) {
      debugPrint('Error launching URL: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    final currentYear = DateTime.now().year.toString();

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.get('about_us')),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 20),

            // --- 1. App Logo ---
            Container(
              height: 120,
              width: 120,
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Image.asset(
                  'assets/icons/AppIcon-1024.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // --- 2. App Name ---
            Text(
              'Rahnoma',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).primaryColor,
                  ),
            ),

            const SizedBox(height: 8),

            // --- 3. Version (Dynamic) ---
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return Text(
                    '${loc.get('version')} ...',
                    style: TextStyle(color: Colors.grey[600]),
                  );
                }

                final version = snapshot.data!.version;

                return Text(
                  '${loc.get('version')} $version',
                  style: TextStyle(color: Colors.grey[600]),
                );
              },
            ),

            const SizedBox(height: 30),

            // --- 4. Description ---
            Text(
              loc.get('about_us_description'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, height: 1.5),
            ),

            const SizedBox(height: 40),

            const Divider(),

            // --- 5. Contact Support ---
            ListTile(
              leading: const Icon(Icons.email_outlined),
              title: Text(loc.get('contact_support')),
              subtitle: const Text("info@rahnoma.com"),
              onTap: () => _launchUrl('mailto:info@rahnoma.com'),
            ),

            // --- 6. Website Link ---
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(loc.get('visit_website')),
              subtitle: const Text("www.rahnomaofficial.com"),
              onTap: () => _launchUrl('https://www.rahnomaofficial.com'),
            ),

            const Divider(),

            const SizedBox(height: 20),

            // --- 7. Copyright ---
            Text(
              "© $currentYear Rahnoma Inc. All rights reserved.",
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}