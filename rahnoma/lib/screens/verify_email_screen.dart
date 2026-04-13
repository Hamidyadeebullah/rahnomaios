// lib/screens/verify_email_screen.dart
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../i18n/app_localizations.dart'; // <--- 1. Import Localization

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({Key? key}) : super(key: key);

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _sending = false;
  bool _checking = false;
  DateTime? _lastSent;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    // optional: poll every few seconds so user doesn't need to tap
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) => _checkNow());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _sendVerification() async {
    // 2. Get Localization helper inside async method (check mounted)
    if (!mounted) return;
    final loc = AppLocalizations.of(context)!;
    
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    if (_lastSent != null &&
        DateTime.now().difference(_lastSent!) < const Duration(seconds: 30)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.get('wait_resend'))), // Localized
      );
      return;
    }
    
    setState(() => _sending = true);
    try {
      await user.sendEmailVerification();
      _lastSent = DateTime.now();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${loc.get('email_sent_to')} ${user.email}.')), // Localized
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${loc.get('error')}: $e')), // Localized
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _checkNow() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _checking = true);
    await user.reload();
    final refreshed = FirebaseAuth.instance.currentUser;
    if (refreshed != null && refreshed.emailVerified) {
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
      return;
    }
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _changeAccount() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/auth', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    // 3. Initialize Localization
    final loc = AppLocalizations.of(context)!;
    
    final email = FirebaseAuth.instance.currentUser?.email ?? '---';

    return Scaffold(
      appBar: AppBar(title: Text(loc.get('verify_email_title'))), // Localized
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.mark_email_unread_outlined, size: 56),
                    const SizedBox(height: 12),
                    Text(loc.get('sent_link_to'), // Localized
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(email, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 16),
                    Text(
                      loc.get('open_link_msg'), // Localized
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _sending ? null : _sendVerification,
                            icon: const Icon(Icons.email_outlined),
                            label: _sending
                                ? const SizedBox(
                                    width: 16, height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2))
                                : Text(loc.get('resend_email')), // Localized
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _checking ? null : _checkNow,
                            child: _checking
                                ? const SizedBox(
                                    width: 16, height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2))
                                : Text(loc.get('i_verified')), // Localized
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _changeAccount,
                      child: Text(loc.get('use_diff_account')), // Localized
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}