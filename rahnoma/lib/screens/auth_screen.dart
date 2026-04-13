import 'dart:async';
import 'dart:math'; // Added for Apple Sign-In nonce generation
import 'dart:convert'; // Added for Apple Sign-In nonce encoding
import 'package:crypto/crypto.dart'; // Added for Apple Sign-In sha256
import 'package:sign_in_with_apple/sign_in_with_apple.dart'; // Added for Apple Sign-In

import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart' as g;

import 'pre_home_filter_screen.dart';
import 'terms_privacy_screen.dart'; 
import '../services/user_service.dart';
import '../i18n/app_localizations.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({Key? key}) : super(key: key);
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  // --- Controllers ---
  final _inEmail = TextEditingController();
  final _inPass = TextEditingController();
  final _upName = TextEditingController();
  final _upEmail = TextEditingController();
  final _upPass = TextEditingController();
  final _upPass2 = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  // --- Keys ---
  final _signInFormKey = GlobalKey<FormState>();
  final _signUpFormKey = GlobalKey<FormState>();

  // --- State ---
  late TabController _tabController;
  Timer? _timer;

  String? _verificationId;
  String? _error;
  
  bool _codeSent = false;
  bool _showPhone = false;
  bool _loading = false;
  bool _inPassObscure = true;
  bool _upPassObscure = true;
  bool _upPass2Obscure = true;
  
  // Terms & Timer State
  bool _agreedToTerms = false;
  int _start = 30;
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
        _checkIOSConfiguration();

    });
  }

  @override
  void dispose() {
    for (var c in [_inEmail, _inPass, _upName, _upEmail, _upPass, _upPass2, _phoneCtrl, _codeCtrl]) {
      c.dispose();
    }
    _tabController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startResendTimer() {
    setState(() {
      _start = 30;
      _canResend = false;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_start == 0) {
        setState(() {
          _canResend = true;
          t.cancel();
        });
      } else {
        setState(() => _start--);
      }
    });
  }

  // --- LEGAL NAVIGATION ---
  void _openLegalPage(String key) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TermsPrivacyScreen(titleKey: key),
      ),
    );
  }

  // ===========================================================================
  // UI BUILD METHODS
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    
    return Scaffold(
      appBar: AppBar(title: Text(loc.get('sign_in_title'))),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          final padding = isMobile ? 16.0 : 32.0;

          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(padding),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null) _ErrorBanner(message: _error!),

                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            TabBar(
                              controller: _tabController,
                              labelColor: Theme.of(context).primaryColor,
                              unselectedLabelColor: Colors.grey,
                              indicatorSize: TabBarIndicatorSize.tab,
                              labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                              tabs: [
                                Tab(text: loc.get('sign_in')),
                                Tab(text: loc.get('sign_up')),
                              ],
                            ),
                            const SizedBox(height: 20),
                            _tabController.index == 0 
                              ? _buildSignInForm(loc) 
                              : _buildSignUpForm(loc),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),
                    _buildSocialDivider(loc),
                    const SizedBox(height: 24),

                    // --- NEW: APPLE SIGN IN BUTTON ---
                    _buildAppleButton(loc),
                    const SizedBox(height: 8),
                    // ---------------------------------

                    _buildGoogleButton(loc),
                    const SizedBox(height: 8),
                    _buildPhoneToggle(loc),

                    AnimatedSize(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                      child: _showPhone 
                        ? Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: _buildPhonePanel(loc),
                          )
                        : const SizedBox.shrink(),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // --- NEW: CONTINUE AS GUEST BUTTON ---
                    TextButton(
                      onPressed: _loading ? null : _guestSignIn,
                      child: Text(
                        loc.get('continue_as_guest') ?? 'Continue as Guest',
                        style: const TextStyle(
                          color: Colors.grey,
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // --- Reusable Terms Checkbox Widget ---
  Widget _buildTermsCheckbox(AppLocalizations loc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 24, 
          width: 24,
          child: Checkbox(
            value: _agreedToTerms,
            onChanged: (v) => setState(() => _agreedToTerms = v ?? false),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _agreedToTerms = !_agreedToTerms),
            child: RichText(
              text: TextSpan(
                text: loc.get('i_agree_to') ?? 'I agree to the ',
                style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color, fontSize: 13),
                children: [
                  TextSpan(
                    text: loc.get('terms_of_service') ?? 'Terms of Service',
                    style: TextStyle(
                      color: Theme.of(context).primaryColor, 
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                    recognizer: TapGestureRecognizer()..onTap = () => _openLegalPage('terms_of_service'),
                  ),
                  TextSpan(text: loc.get('and') ?? ' and '),
                  TextSpan(
                    text: loc.get('privacy_policy') ?? 'Privacy Policy',
                    style: TextStyle(
                      color: Theme.of(context).primaryColor, 
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                    recognizer: TapGestureRecognizer()..onTap = () => _openLegalPage('privacy_policy'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSignInForm(AppLocalizations loc) {
    return Form(
      key: _signInFormKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTextField(
            controller: _inEmail,
            label: loc.get('email'),
            icon: Icons.mail_outline,
            inputType: TextInputType.emailAddress,
            validator: (v) => (v == null || v.isEmpty) ? loc.get('required') : null,
          ),
          _buildTextField(
            controller: _inPass,
            label: loc.get('password'),
            icon: Icons.lock_outline,
            obscureText: _inPassObscure,
            onToggleObscure: () => setState(() => _inPassObscure = !_inPassObscure),
            validator: (v) => (v == null || v.length < 6) ? loc.get('min_6_chars') : null,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _loading ? null : _emailSignIn,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _loadingIndicator() ?? Text(loc.get('sign_in')),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _loading ? null : _resetPassword,
              child: Text(loc.get('forgot_password')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignUpForm(AppLocalizations loc) {
    return Form(
      key: _signUpFormKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTextField(
            controller: _upName,
            label: loc.get('full_name_optional'),
            icon: Icons.person_outline,
          ),
          _buildTextField(
            controller: _upEmail,
            label: loc.get('email'),
            icon: Icons.mail_outline,
            inputType: TextInputType.emailAddress,
            validator: (v) => (v == null || v.isEmpty) ? loc.get('required') : null,
          ),
          _buildTextField(
            controller: _upPass,
            label: loc.get('password'),
            icon: Icons.lock_outline,
            obscureText: _upPassObscure,
            onToggleObscure: () => setState(() => _upPassObscure = !_upPassObscure),
            validator: (v) => (v == null || v.length < 6) ? loc.get('min_6_chars') : null,
          ),
          _buildTextField(
            controller: _upPass2,
            label: loc.get('confirm_password'),
            icon: Icons.lock_outline,
            obscureText: _upPass2Obscure,
            onToggleObscure: () => setState(() => _upPass2Obscure = !_upPass2Obscure),
            validator: (v) => (v == null || v.length < 6) ? loc.get('min_6_chars') : null,
          ),
          
          const SizedBox(height: 12),
          
          // Reused Helper
          _buildTermsCheckbox(loc),

          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              // Disable button if loading OR not agreed
              onPressed: (_loading || !_agreedToTerms) ? null : _emailSignUp,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _loadingIndicator() ?? Text(loc.get('create_account')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhonePanel(AppLocalizations loc) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (!_codeSent) ...[
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                enabled: !_loading, // Lock input while loading
                decoration: InputDecoration(
                  labelText: loc.get('phone_hint'),
                  hintText: '+93XXXXXXXXX',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                ),
              ),
              const SizedBox(height: 12),
              
              // --- Checkbox for Phone Auth as well ---
              _buildTermsCheckbox(loc),
              
              const SizedBox(height: 12),
              
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  // Disable button if loading OR not agreed
                  onPressed: (_loading || !_agreedToTerms) ? null : _sendCode,
                  child: _loading 
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                          const SizedBox(width: 12),
                          Text(loc.get('verifying_status') ?? 'Verifying...', style: const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      )
                    : Text(loc.get('send_code')),
                ),
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${loc.get('sms_code_sent_to') ?? 'SMS sent to'} ${_phoneCtrl.text}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14, 
                    color: Theme.of(context).textTheme.bodySmall?.color
                  ),
                ),
              ),
              
              TextField(
                controller: _codeCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: loc.get('sms_code'),
                  prefixIcon: const Icon(Icons.sms_outlined),
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _loading ? null : _verifyCode,
                  child: _loadingIndicator() ?? Text(loc.get('verify_continue')),
                ),
              ),
              const SizedBox(height: 8),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: (_loading || !_canResend) ? null : _sendCode,
                    child: Text(
                      _canResend 
                      ? (loc.get('resend_code') ?? 'Resend Code') 
                      : '${loc.get('resend_in') ?? 'Resend in'} ${_start}s',
                      style: TextStyle(
                        color: _canResend 
                          ? Theme.of(context).primaryColor 
                          : Colors.grey
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loading ? null : _changeNumber, 
                    child: Text(loc.get('change_number') ?? 'Change Number'),
                  ),
                ],
              )
            ],
          ],
        ),
      ),
    );
  }

  // --- Helpers ---

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? inputType,
    bool obscureText = false,
    VoidCallback? onToggleObscure,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: inputType,
        obscureText: obscureText,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          suffixIcon: onToggleObscure != null
              ? IconButton(
                  icon: Icon(obscureText ? Icons.visibility_off : Icons.visibility),
                  onPressed: onToggleObscure,
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildSocialDivider(AppLocalizations loc) {
    return Row(
      children: [
        Expanded(child: Divider(color: Colors.grey.shade300)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            loc.get('or_continue_with'),
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ),
        Expanded(child: Divider(color: Colors.grey.shade300)),
      ],
    );
  }

  // --- APPLE SIGN IN WIDGET ---
  Widget _buildAppleButton(AppLocalizations loc) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : _apple,
        icon: const Icon(Icons.apple, size: 28),
        label: Text(loc.get('apple') ?? 'Continue with Apple'),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          side: BorderSide(color: Colors.grey.shade400),
          foregroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black,
        ),
      ),
    );
  }

  Widget _buildGoogleButton(AppLocalizations loc) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : _google,
        icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
        label: Text(loc.get('google')),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          side: BorderSide(color: Colors.grey.shade400),
        ),
      ),
    );
  }

  Widget _buildPhoneToggle(AppLocalizations loc) {
    return Center(
      child: TextButton.icon(
        onPressed: _loading ? null : () => setState(() => _showPhone = !_showPhone),
        icon: Icon(_showPhone ? Icons.keyboard_arrow_up : Icons.phone_iphone),
        label: Text(_showPhone ? loc.get('hide_phone') : loc.get('use_phone')),
      ),
    );
  }

  Widget? _loadingIndicator() {
    return _loading
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        : null;
  }

  // ===========================================================================
  // LOGIC & AUTH METHODS
  // ===========================================================================

  Future<void> _changeNumber() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 200));
    
    if (!mounted) return;
    setState(() {
      _loading = false;
      _codeSent = false;
      _codeCtrl.clear();
      _verificationId = null;
      _timer?.cancel();
    });
  }

  Future<void> _runBusyAction(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _finishLogin(User user) async {
    try {
      await UserService().createUserIfMissing(user);
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const PreHomeFilterScreen()),
    );
  }

  // --- GUEST SIGN IN LOGIC ---
  Future<void> _guestSignIn() async {
    await _runBusyAction(() async {
      await FirebaseAuth.instance.signInAnonymously();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PreHomeFilterScreen()),
      );
    });
  }

  // --- APPLE SIGN IN LOGIC & NONCE GENERATOR ---
  String _generateNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }

  Future<void> _apple() async {
    await _runBusyAction(() async {
      final rawNonce = _generateNonce();
      final bytes = utf8.encode(rawNonce);
      final digest = sha256.convert(bytes);
      final hashedNonce = digest.toString();

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        accessToken: appleCredential.authorizationCode,
        rawNonce: rawNonce,
      );

      final userCred = await FirebaseAuth.instance.signInWithCredential(oauthCredential);
      final user = userCred.user;

      // UPDATE USER PROFILE WITH NAME FROM APPLE
      // Note: Apple only shares these details on the FIRST sign-in.
      if (user != null) {
        String? displayName = user.displayName;

        // Extract name from Apple response if Firebase hasn't captured it
        if (displayName == null || displayName.isEmpty) {
          final first = appleCredential.givenName ?? '';
          final last = appleCredential.familyName ?? '';
          displayName = '$first $last'.trim();
          
          if (displayName.isNotEmpty) {
            await user.updateDisplayName(displayName);
            await user.reload(); // Ensure profile is refreshed
          }
        }
      }

      await _finishLogin(FirebaseAuth.instance.currentUser!);
    });
  }

  Future<void> _google() async {
    await _runBusyAction(() async {
      UserCredential cred;
      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        cred = await FirebaseAuth.instance.signInWithPopup(provider);
      } else {
        await g.GoogleSignIn.instance.initialize();
        final account = await g.GoogleSignIn.instance.authenticate(
          scopeHint: const ['email'],
        );
        final idToken = account.authentication.idToken;
        if (idToken == null) throw Exception('Google Sign-In did not return an ID token');
        
        final c = GoogleAuthProvider.credential(idToken: idToken);
        cred = await FirebaseAuth.instance.signInWithCredential(c);
      }
      await _finishLogin(cred.user!);
    });
  }

  Future<void> _emailSignIn() async {
    if (!_signInFormKey.currentState!.validate()) return;
    await _runBusyAction(() async {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _inEmail.text.trim(),
        password: _inPass.text.trim(),
      );
      await cred.user!.reload();
      final user = FirebaseAuth.instance.currentUser!;
      if (!user.emailVerified) {
        if (mounted) Navigator.pushReplacementNamed(context, '/verify-email');
      } else {
        await _finishLogin(user);
      }
    });
  }

  Future<void> _emailSignUp() async {
    final loc = AppLocalizations.of(context)!;
    if (!_signUpFormKey.currentState!.validate()) return;
    
    if (_upPass.text.trim() != _upPass2.text.trim()) {
      setState(() => _error = loc.get('passwords_do_not_match'));
      return;
    }

    await _runBusyAction(() async {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _upEmail.text.trim(),
        password: _upPass.text.trim(),
      );
      if (_upName.text.trim().isNotEmpty) {
        await cred.user!.updateDisplayName(_upName.text.trim());
      }
      try {
        await UserService().createUserIfMissing(cred.user!);
      } catch (e) {
        debugPrint('Error creating Firestore user document: $e');
      }

      await cred.user!.sendEmailVerification();
      if (mounted) Navigator.pushReplacementNamed(context, '/verify-email');
    });
  }

  Future<void> _resetPassword() async {
    final loc = AppLocalizations.of(context)!;
    final email = _inEmail.text.trim();
    if (email.isEmpty) {
      setState(() => _error = '${loc.get('email')} ${loc.get('required')}');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.get('reset_email_sent'))),
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _sendCode() async {
  final loc = AppLocalizations.of(context)!;
  final phone = _phoneCtrl.text.trim();
  
  // Log phone number (masked for privacy)
  print('📱 [Phone Auth] Starting phone verification for: ${phone.substring(0, phone.length-3)}***');
  
  if (!phone.startsWith('+')) {
    print('❌ [Phone Auth] Invalid phone format - missing country code');
    setState(() => _error = loc.get('enter_valid_phone'));
    return;
  }

  // Visual Feedback
  setState(() {
    _loading = true;
    _error = null;
  });
  
  // LOGGING: Show snackbar immediately
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(loc.get('device_security_check') ?? 'Checking security...')),
  );

  print('🔐 [Phone Auth] Calling Firebase verifyPhoneNumber...');
  print('📞 [Phone Auth] Phone number: $phone');
  print('📱 [Phone Auth] Platform: ${kIsWeb ? "Web" : "Mobile"}');
  print('🍎 [Phone Auth] iOS detection: ${!kIsWeb && (Theme.of(context).platform == TargetPlatform.iOS)}');
  
  await FirebaseAuth.instance.verifyPhoneNumber(
    phoneNumber: phone,
    verificationCompleted: (cred) async {
      print('✅ [Phone Auth] verificationCompleted triggered - auto-verification succeeded');
      print('🔑 [Phone Auth] Credential received, attempting auto sign-in...');
      try {
        final res = await FirebaseAuth.instance.signInWithCredential(cred);
        print('✅ [Phone Auth] Auto sign-in successful for user: ${res.user?.uid}');
        await _finishLogin(res.user!);
      } catch (e) {
        print('❌ [Phone Auth] Auto sign-in failed: $e');
        setState(() => _error = 'Auto-verification failed: $e');
      }
    },
    verificationFailed: (e) {
      print('❌ [Phone Auth] verificationFailed triggered!');
      print('🔴 [Phone Auth] Error code: ${e.code}');
      print('🔴 [Phone Auth] Error message: ${e.message}');
      print('🔴 [Phone Auth] Full error: $e');
      
      // iOS specific error detection
      if (e.code == 'internal-error') {
        print('⚠️ [Phone Auth] INTERNAL ERROR on iOS - this usually means:');
        print('   1. Missing or incorrect GoogleService-Info.plist');
        print('   2. Missing APNs token registration');
        print('   3. Push Notifications capability not enabled');
        print('   4. FirebaseApp.configure() not called in AppDelegate');
        print('   5. URL scheme not properly configured');
        
        // Additional iOS diagnostics
        if (!kIsWeb && Theme.of(context).platform == TargetPlatform.iOS) {
          print('🍎 [iOS Specific] Please verify:');
          print('   - GoogleService-Info.plist exists in ios/Runner/');
          print('   - Push Notifications capability is enabled in Xcode');
          print('   - AppDelegate has proper Firebase configuration');
          print('   - REVERSED_CLIENT_ID is in Info.plist URL schemes');
        }
      } else if (e.code == 'app-not-authorized') {
        print('⚠️ [Phone Auth] App not authorized - check Firebase Console iOS app configuration');
      } else if (e.code == 'invalid-api-key') {
        print('⚠️ [Phone Auth] Invalid API key - check GoogleService-Info.plist');
      } else if (e.code == 'network-request-failed') {
        print('⚠️ [Phone Auth] Network error - check internet connection');
      } else if (e.code == 'too-many-requests') {
        print('⚠️ [Phone Auth] Too many requests - try again later');
      }
      
      setState(() {
        _loading = false;
        _error = '${e.code}: ${e.message}';
      });
    },
    codeSent: (id, token) {
      print('✅ [Phone Auth] codeSent triggered - SMS successfully sent!');
      print('📨 [Phone Auth] Verification ID: ${id.substring(0, 8)}...');
      print('🔄 [Phone Auth] Resend token available: ${token != null}');
      setState(() {
        _loading = false;
        _codeSent = true;
        _verificationId = id;
        _startResendTimer();
      });
      print('🎉 [Phone Auth] Ready for code input!');
    },
    codeAutoRetrievalTimeout: (id) {
      print('⏰ [Phone Auth] codeAutoRetrievalTimeout - auto-retrieval timed out');
      print('📝 [Phone Auth] Last verification ID: ${id.substring(0, 8)}...');
      _verificationId = id;
    },
    timeout: const Duration(seconds: 60),
  );
  
  print('🏁 [Phone Auth] verifyPhoneNumber call completed (callback will handle result)');
}

Future<void> _verifyCode() async {
  final loc = AppLocalizations.of(context)!;
  
  print('🔐 [Phone Auth] Starting code verification');
  print('📝 [Phone Auth] Verification ID present: ${_verificationId != null}');
  print('🔢 [Phone Auth] Code entered: ${_codeCtrl.text.trim()}');
  
  if (_verificationId == null) {
    print('❌ [Phone Auth] No verification ID - need to request new code');
    setState(() => _error = 'Please request a new verification code');
    return;
  }
  
  final sms = _codeCtrl.text.trim();
  
  if (sms.length < 4) {
    print('❌ [Phone Auth] SMS code too short: ${sms.length} characters');
    setState(() => _error = '${loc.get('sms_code')} ${loc.get('required')}');
    return;
  }

  print('✅ [Phone Auth] Attempting credential creation...');
  
  await _runBusyAction(() async {
    print('🔑 [Phone Auth] Creating phone auth credential...');
    final cred = PhoneAuthProvider.credential(
      verificationId: _verificationId!,
      smsCode: sms,
    );
    print('✅ [Phone Auth] Credential created successfully');
    
    print('🔓 [Phone Auth] Signing in with credential...');
    final res = await FirebaseAuth.instance.signInWithCredential(cred);
    print('✅ [Phone Auth] Sign-in successful!');
    print('👤 [Phone Auth] User UID: ${res.user?.uid}');
    print('📧 [Phone Auth] User email: ${res.user?.email ?? "No email"}');
    
    await _finishLogin(res.user!);
    print('🎉 [Phone Auth] Phone login flow completed successfully!');
  });
}
void _checkIOSConfiguration() {
  if (!kIsWeb && Theme.of(context).platform == TargetPlatform.iOS) {
    print('🍎 === iOS CONFIGURATION CHECK ===');
    print('Checking Firebase Auth iOS setup:');
    print('1. GoogleService-Info.plist should be in ios/Runner/');
    print('2. AppDelegate should have FirebaseApp.configure()');
    print('3. AppDelegate should have APNs token methods');
    print('4. Push Notifications capability should be enabled');
    print('5. URL scheme should be in Info.plist');
    print('6. REVERSED_CLIENT_ID should match Firebase console');
    print('================================');
  }
}

@override
void setState(VoidCallback fn) {
  // Add this to track state changes during auth flow
  print('🔄 [UI] State update triggered');
  super.setState(fn);
}
}


class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(.1),
        border: Border.all(color: Colors.red.withOpacity(.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red[700], size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: TextStyle(color: Colors.red[900])),
          ),
        ],
      ),
    );
  }
}
