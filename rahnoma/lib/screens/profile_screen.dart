// lib/screens/profile_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../widgets/app_drawer.dart';
import '../i18n/app_localizations.dart';
import '../main.dart';
import '../services/currency_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Controllers for the edit dialog
  final _firstCtrl = TextEditingController();
  final _surCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  bool _saving = false;
  String? _error;

  User? get _user => FirebaseAuth.instance.currentUser;

  String _initialsFor(String? firstName, String? surname) {
    final first =
        (firstName?.trim().isNotEmpty == true) ? firstName!.trim()[0] : '';
    final last =
        (surname?.trim().isNotEmpty == true) ? surname!.trim()[0] : '';
    final initials = (first + last).toUpperCase();
    return initials.isNotEmpty ? initials : '?';
  }

  Future<void> _editProfile(Map<String, dynamic> currentData) async {
    final u = _user;
    if (u == null) return;

    final loc = AppLocalizations.of(context)!;

    // --- PRE-FILLING LOGIC ---
    final String existingFirstName = currentData['firstName'] ?? '';
    final String existingSurname = currentData['surname'] ?? '';
    final String existingPhone = currentData['phoneNumber'] ?? '';

    if (existingFirstName.isEmpty && existingSurname.isEmpty) {
      final displayName = u.displayName?.trim();
      if (displayName != null && displayName.isNotEmpty) {
        final parts = displayName.split(' ');
        if (parts.length >= 2) {
          _firstCtrl.text = parts.sublist(0, parts.length - 1).join(' ');
          _surCtrl.text = parts.last;
        } else {
          _firstCtrl.text = displayName;
          _surCtrl.text = '';
        }
      } else {
        _firstCtrl.text = '';
        _surCtrl.text = '';
      }
    } else {
      _firstCtrl.text = existingFirstName;
      _surCtrl.text = existingSurname;
    }

    _phoneCtrl.text =
        existingPhone.isNotEmpty ? existingPhone : (u.phoneNumber ?? '');

    // ---------------------------------

    final newData = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.get('edit_profile') ?? 'Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _firstCtrl,
                decoration: InputDecoration(
                  labelText: loc.get('first_name') ?? 'First Name',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _surCtrl,
                decoration: InputDecoration(
                  labelText: loc.get('surname') ?? 'Surname',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: loc.get('phone_number') ?? 'Phone Number',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(loc.get('cancel') ?? 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx, {
                'first': _firstCtrl.text.trim(),
                'sur': _surCtrl.text.trim(),
                'phone': _phoneCtrl.text.trim(),
              });
            },
            child: Text(loc.get('save') ?? 'Save'),
          ),
        ],
      ),
    );

    if (newData == null) return;

    final newFirstName = newData['first'] ?? '';
    final newSurname = newData['sur'] ?? '';

    if (newFirstName.isEmpty || newSurname.isEmpty) {
      setState(() => _error = loc.get('required') ?? 'Required fields missing');
      return;
    }

    try {
      setState(() {
        _saving = true;
        _error = null;
      });

      final doc = FirebaseFirestore.instance.collection('users').doc(u.uid);

      await doc.set({
        'firstName': newFirstName,
        'surname': newSurname,
        'phoneNumber': newData['phone'],
        'email': u.email,
      }, SetOptions(merge: true));

      await u.updateDisplayName('$newFirstName $newSurname');
      await u.reload();

      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(loc.get('profile_updated') ?? 'Profile Updated')));
    } catch (e) {
      setState(() => _error = '${loc.get('error')}: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ===========================================================================
  // NEW: ACCOUNT DELETION LOGIC (APPLE GUIDELINE 5.1.1v)
  // ===========================================================================
  Future<void> _confirmAndDeleteAccount(User user) async {
    final loc = AppLocalizations.of(context)!;
    
    // 1. Show Confirmation Dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.get('delete_account_confirm') ?? 'Delete Account?'),
        content: Text(loc.get('delete_account_msg') ?? 
            'This will permanently delete your profile, all your posts, and your saved favorites. This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc.get('cancel') ?? 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(loc.get('delete') ?? 'Delete', style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _saving = true);

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();

      // 2. Find and delete all properties owned by this user
      final propsSnap = await db.collection('properties').where('ownerId', isEqualTo: user.uid).get();
      for (var doc in propsSnap.docs) {
        batch.delete(doc.reference);
      }

      // 3. Delete user's favorites subcollection
      final favsSnap = await db.collection('users').doc(user.uid).collection('favorites').get();
      for (var doc in favsSnap.docs) {
        batch.delete(doc.reference);
      }

      // 4. Delete the main user document
      batch.delete(db.collection('users').doc(user.uid));

      // Execute all database deletions at once
      await batch.commit();

      // 5. Delete Firebase Auth Account
      await user.delete();

      if (!mounted) return;
      // Kick them to the auth screen
      Navigator.pushNamedAndRemoveUntil(context, '/auth', (_) => false);
      
    } on FirebaseAuthException catch (e) {
      // FIREBASE SECURITY PROTOCOL: If they haven't logged in recently, it blocks deletion.
      if (e.code == 'requires-recent-login') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.get('requires_recent_login') ?? 
              'For security reasons, please log out, log back in, and try deleting your account again.'),
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${loc.get('error')}: ${e.message}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${loc.get('error')}: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
  // ===========================================================================

  @override
  void dispose() {
    _firstCtrl.dispose();
    _surCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(loc.get('profile') ?? 'Profile')),
      drawer: const AppDrawer(),
      body: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, authSnapshot) {
          if (authSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (authSnapshot.hasError) {
            return Center(
                child: Text('${loc.get('error')}: ${authSnapshot.error}'));
          }

          final u = authSnapshot.data;

          // === NOT LOGGED IN / GUEST ===
          if (u == null || u.isAnonymous) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person_outline, size: 64),
                          const SizedBox(height: 12),
                          Text(loc.get('not_signed_in') ?? 'Not signed in'),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () async {
                              await FirebaseAuth.instance.signOut();
                              if (!mounted) return;
                              Navigator.pushReplacementNamed(context, '/auth');
                            },
                            child: Text(loc.get('sign_in') ?? 'Sign In'),
                          ),
                          const SizedBox(height: 24),
                          // Language & Currency Settings
                          const Divider(),
                          const SizedBox(height: 16),
                          _buildLanguageDropdown(context, loc),
                          const SizedBox(height: 12),
                          _buildCurrencyDropdown(context, loc),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          // === LOGGED IN (REAL USER) ===
          final userDocRef =
              FirebaseFirestore.instance.collection('users').doc(u.uid);

          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: userDocRef.snapshots(),
            builder: (context, profileSnapshot) {
              if (profileSnapshot.hasError) {
                return Center(
                  child: Text('${loc.get('error')}: ${profileSnapshot.error}'),
                );
              }

              if (profileSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final data = profileSnapshot.data?.data() ?? <String, dynamic>{};
              final firstName = data['firstName'] as String?;
              final surname = data['surname'] as String?;
              final phoneNumber = data['phoneNumber'] as String?;
              final isVerified = data['isVerified'] as bool? ?? false;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // --- Profile Header ---
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 36,
                                  child: Text(
                                    _initialsFor(firstName, surname),
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8.0,
                                  children: [
                                    Text(
                                      (firstName?.isNotEmpty == true &&
                                              surname?.isNotEmpty == true)
                                          ? '$firstName $surname'
                                          : (u.email ?? ''),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                      textAlign: TextAlign.center,
                                    ),
                                    if (isVerified)
                                      const Icon(
                                        Icons.verified,
                                        color: Colors.blue,
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // --- Profile Details ---
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 1,
                          child: Column(
                            children: [
                              ListTile(
                                leading: const Icon(Icons.email_outlined),
                                title: Text(loc.get('email') ?? 'Email'),
                                subtitle: Text(u.email ?? '---'),
                              ),
                              const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                              ListTile(
                                leading: const Icon(Icons.phone_outlined),
                                title: Text(loc.get('phone_number') ?? 'Phone'),
                                subtitle: Text(
                                  (phoneNumber?.isNotEmpty == true)
                                      ? phoneNumber!
                                      : '---',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // --- App Preferences (Language & Currency) ---
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  loc.get('settings') ?? 'Settings',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(
                                        color: Colors.grey[700],
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 16),
                                _buildLanguageDropdown(context, loc),
                                const SizedBox(height: 16),
                                _buildCurrencyDropdown(context, loc),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.red),
                              textAlign: TextAlign.center,
                            ),
                          ),

                        // --- Action Buttons ---
                        FilledButton.icon(
                          onPressed: _saving ? null : () => _editProfile(data),
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.edit_outlined),
                          label: Text(loc.get('edit_profile') ?? 'Edit Profile'),
                        ),
                        const SizedBox(height: 8),
                        
                        // LOGOUT BUTTON
                        OutlinedButton.icon(
                          onPressed: () async {
                            await FirebaseAuth.instance.signOut();
                            if (!mounted) return;
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              '/auth',
                              (_) => false,
                            );
                          },
                          icon: const Icon(Icons.logout),
                          label: Text(loc.get('log_out') ?? 'Log Out'),
                        ),
                        const SizedBox(height: 16),
                        
                        // --- NEW: DELETE ACCOUNT BUTTON ---
                        FilledButton.icon(
                          onPressed: _saving ? null : () => _confirmAndDeleteAccount(u),
                          icon: const Icon(Icons.delete_forever),
                          label: Text(loc.get('delete_account') ?? 'Delete Account'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red[700],
                            foregroundColor: Colors.white,
                          ),
                        ),

                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // --- Language Selector ---
  Widget _buildLanguageDropdown(BuildContext context, AppLocalizations loc) {
    final Map<String, String> languages = {
      'en': 'English',
      'ps': 'پښتو',
      'fa': 'فارسی دری',
    };

    return DropdownButtonFormField<String>(
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.language),
        labelText: "Language / ژبه / زبان",
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      isExpanded: true,
      value: loc.locale.languageCode,
      items: languages.entries.map((entry) {
        return DropdownMenuItem<String>(
          value: entry.key,
          child: Text(
            entry.value,
            style: const TextStyle(fontWeight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: (String? newCode) {
        if (newCode != null) {
          MyApp.setLocale(context, Locale(newCode));
        }
      },
    );
  }

  // --- Currency Selector ---
  Widget _buildCurrencyDropdown(BuildContext context, AppLocalizations loc) {
    return ValueListenableBuilder<String>(
      valueListenable: CurrencyService(),
      builder: (context, currencyCode, _) {
        return DropdownButtonFormField<String>(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.currency_exchange),
            labelText: "Currency / اسعار", 
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          isExpanded: true,
          value: currencyCode, // Shows 'USD' or 'AFN'
          items: const [
            DropdownMenuItem(
              value: 'USD',
              child: Text(
                'United States Dollar (\$)',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            DropdownMenuItem(
              value: 'AFN',
              child: Text(
                'Afghan Afghani AFN',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
          onChanged: (String? newCode) {
            if (newCode != null) {
              CurrencyService().setCurrency(newCode);
            }
          },
        );
      },
    );
  }
}