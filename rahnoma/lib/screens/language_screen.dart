import 'package:flutter/material.dart';
import '../main.dart'; // Needed to access MyApp.setLocale

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({Key? key}) : super(key: key);

  void _chooseLanguage(BuildContext context, String code) {
    // 1. Update the language globally (saves to Prefs & rebuilds app)
    MyApp.setLocale(context, Locale(code));

    // 2. Navigate to Root ('/')
    // This allows main.dart to decide if the user should go to Home or Auth
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    // Using the Facebook-style theme colors from your main.dart
    const fbBlue = Color(0xFF1877F2);

    return Scaffold(
      appBar: AppBar(title: const Text('Select Language')),
      // FIXED: Added SingleChildScrollView to prevent overflow errors on small screens
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.language, size: 64, color: fbBlue),
                const SizedBox(height: 32),
                const Text(
                  'Please select your language\nلطفا زبان خود را انتخاب کنید\nمهرباني وکړئ خپله ژبه غوره کړئ',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 48),
                _LanguageButton(
                  label: 'فارسی دری',
                  onPressed: () => _chooseLanguage(context, 'fa'),
                ),
                const SizedBox(height: 16),
                _LanguageButton(
                  label: 'پښتو',
                  onPressed: () => _chooseLanguage(context, 'ps'),
                ),
                const SizedBox(height: 16),
                _LanguageButton(
                  label: 'English',
                  onPressed: () => _chooseLanguage(context, 'en'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Helper button to keep code clean
class _LanguageButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _LanguageButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    const fbBlue = Color(0xFF1877F2);

    return SizedBox(
      height: 50,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: fbBlue, width: 1.5),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
