import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle; // To load assets
import 'package:flutter_markdown/flutter_markdown.dart'; // To render text
import '../i18n/app_localizations.dart';

class TermsPrivacyScreen extends StatelessWidget {
  final String titleKey; // 'terms_of_service' or 'privacy_policy'
  
  const TermsPrivacyScreen({Key? key, required this.titleKey}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    // Get current language code (en, fa, ps)
    final lang = loc.locale.languageCode; 
    
    // Determine which file to load
    // Note: You can separate Terms and Privacy into different files if you want
    // For now, I'm loading the same file for both since your text combines them.
    String assetPath = 'assets/legal/policy_en.md';
    
    if (lang == 'fa') assetPath = 'assets/legal/policy_fa.md';
    else if (lang == 'ps') assetPath = 'assets/legal/policy_ps.md';

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.get(titleKey)), // "Terms of Service" or "Privacy Policy"
        centerTitle: true,
      ),
      body: FutureBuilder<String>(
        future: rootBundle.loadString(assetPath),
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            return Markdown(
              data: snapshot.data!,
              styleSheet: MarkdownStyleSheet(
                h1: TextStyle(color: Theme.of(context).primaryColor, fontSize: 24, fontWeight: FontWeight.bold),
                h2: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, height: 2),
                p: const TextStyle(fontSize: 16, height: 1.5),
              ),
            );
          } else if (snapshot.hasError) {
            return Center(child: Text('Error loading document'));
          }
          return const Center(child: CircularProgressIndicator());
        },
      ),
    );
  }
}