// lib/widgets/app_drawer.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../screens/admin_users_screen.dart';
import '../i18n/app_localizations.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({Key? key}) : super(key: key);

  bool _isOnRoute(BuildContext context, String name) {
    final route = ModalRoute.of(context);
    return route?.settings.name == name;
  }

  void _goHome(BuildContext context) {
    Navigator.pop(context); // close drawer
    if (_isOnRoute(context, '/home')) return;
    Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final user = FirebaseAuth.instance.currentUser;

    // --- GUEST CHECKER ---
    final isGuest = user?.isAnonymous ?? false;
    final isRealUser = user != null && !isGuest;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // --- SCROLLABLE MENU ITEMS (Takes available space) ---
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // Header
                  UserAccountsDrawerHeader(
                    accountName: Text(
                      isRealUser && user.displayName?.trim().isNotEmpty == true
                          ? user!.displayName!
                          : (isGuest
                              ? (loc.get('guest') ?? 'Guest User')
                              : (user?.email ?? 'User')),
                    ),
                    accountEmail: Text(
                      isGuest
                          ? (loc.get('sign_in_to_save') ??
                              'Sign in for full access')
                          : (user?.email ?? loc.get('not_signed_in') ?? ''),
                    ),
                    currentAccountPicture: CircleAvatar(
                      child: Icon(
                        isGuest ? Icons.person_outline : Icons.person,
                        size: 36,
                      ),
                    ),
                  ),

                  // Home (Everyone sees this)
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: Text(loc.get('home') ?? 'Home'),
                    onTap: () => _goHome(context),
                  ),

                  // Signed in links (Only REAL users see this)
                  if (isRealUser) ...[
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: Text(loc.get('profile') ?? 'Profile'),
                      onTap: () {
                        Navigator.pop(context);
                        if (_isOnRoute(context, '/profile')) return;
                        Navigator.pushNamed(context, '/profile');
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.favorite_border),
                      title: Text(loc.get('my_favorites') ?? 'My Favorites'),
                      onTap: () {
                        Navigator.pop(context);
                        if (_isOnRoute(context, '/favorites')) return;
                        Navigator.pushNamed(context, '/favorites');
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.inventory_2_outlined),
                      title: Text(loc.get('my_posts') ?? 'My Posts'),
                      onTap: () {
                        Navigator.pop(context);
                        if (_isOnRoute(context, '/my-posts')) return;
                        Navigator.pushNamed(context, '/my-posts');
                      },
                    ),

                    // --- ADMIN DASHBOARD LINK ---
                    if (user.email == 'hamidy.adeebullah@gmail.com')
                      ListTile(
                        leading: const Icon(Icons.admin_panel_settings,
                            color: Colors.red),
                        title: Text(
                          loc.get('admin_dashboard') ?? 'Admin',
                          style: const TextStyle(
                              color: Colors.red, fontWeight: FontWeight.bold),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (context) => const AdminUsersScreen()),
                          );
                        },
                      ),
                  ],

                  // About Us (Everyone sees this)
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(loc.get('about_us') ?? 'About Us'),
                    onTap: () {
                      Navigator.pop(context);
                      if (_isOnRoute(context, '/about')) return;
                      Navigator.pushNamed(context, '/about');
                    },
                  ),
                ],
              ),
            ),

            // --- BOTTOM FOOTER (Pinned to bottom) ---
            const Divider(height: 1),
            if (isRealUser)
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(loc.get('log_out') ?? 'Log Out'),
                onTap: () async {
                  Navigator.pop(context);
                  await FirebaseAuth.instance.signOut();
                  Navigator.pushNamedAndRemoveUntil(
                      context, '/auth', (_) => false);
                },
              )
            else
              ListTile(
                leading: const Icon(Icons.login),
                title: Text(loc.get('sign_in') ?? 'Sign In / Sign Up'),
                onTap: () async {
                  Navigator.pop(context);
                  // Signing out clears the ghost session
                  await FirebaseAuth.instance.signOut();
                  Navigator.pushNamedAndRemoveUntil(
                      context, '/auth', (_) => false);
                },
              ),
          ],
        ),
      ),
    );
  }
}
