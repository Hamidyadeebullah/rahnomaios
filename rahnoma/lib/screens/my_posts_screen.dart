// lib/screens/my_posts_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/property.dart';
import '../widgets/app_drawer.dart';
import '../widgets/property_card.dart'; 
import '../widgets/empty_state.dart'; 
import '../i18n/app_localizations.dart'; // <--- 1. Import Localization

class MyPostsScreen extends StatefulWidget {
  const MyPostsScreen({Key? key}) : super(key: key);

  @override
  State<MyPostsScreen> createState() => _MyPostsScreenState();
}

class _MyPostsScreenState extends State<MyPostsScreen> {
  Stream<List<Property>>? _myPostsStream;
  User? _user;

  @override
  void initState() {
    super.initState();
    _user = FirebaseAuth.instance.currentUser;
    _setupStream();
  }

  void _setupStream() {
    if (_user != null) {
      final query = FirebaseFirestore.instance
          .collection('properties')
          .where('ownerId', isEqualTo: _user!.uid)
          .orderBy('createdAt', descending: true);

      setState(() {
        _myPostsStream = query.snapshots().map((snapshot) =>
            snapshot.docs.map((doc) => Property.fromDoc(doc)).toList());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 2. Initialize Localization
    final loc = AppLocalizations.of(context)!;

    // This handles the case where the user is not logged in
    if (_myPostsStream == null || _user == null) {
      return Scaffold(
        appBar: AppBar(title: Text(loc.get('my_posts'))), // <--- Localized
        drawer: const AppDrawer(),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(loc.get('not_signed_in')), // <--- Localized
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  Navigator.pushNamedAndRemoveUntil(
                      context, '/auth', (_) => false);
                },
                child: Text(loc.get('sign_in')), // <--- Localized
              )
            ],
          ),
        ),
      );
    }

    // User is logged in, show the stream
    return Scaffold(
      appBar: AppBar(title: Text(loc.get('my_posts'))), // <--- Localized
      drawer: const AppDrawer(),
      body: StreamBuilder<List<Property>>(
        stream: _myPostsStream,
        builder: (context, snap) {
          // Show a loading spinner while waiting for data
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          // Show an error message if something goes wrong
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  '${loc.get('error')}: ${snap.error}', // <--- Localized
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          }

          final items = snap.data ?? const <Property>[];

          // Show the EmptyState widget if the user has no posts
          if (items.isEmpty) {
            return EmptyState(
              message: loc.get('no_posts_yet'), // <--- Localized (Add to arb)
              icon: Icons.inventory_2_outlined,
            );
          }

          // Re-use the same responsive logic from the home screen
          final isWide = MediaQuery.of(context).size.width > 840;
          if (isWide) {
            // --- GRID VIEW for wide screens ---
            final cross = MediaQuery.of(context).size.width ~/ 360;
            return Padding(
              padding: const EdgeInsets.all(12),
              child: GridView.builder(
                itemCount: items.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cross.clamp(2, 6),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.2,
                ),
                itemBuilder: (_, i) => PropertyCard(
                  property: items[i],
                  isOwnerView: true, // This IS the owner view
                ),
              ),
            );
          } else {
            // --- LIST VIEW for narrow screens ---
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => PropertyCard(
                property: items[i],
                isOwnerView: true, // This IS the owner view
              ),
            );
          }
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, '/create'),
        icon: const Icon(Icons.add),
        label: Text(loc.get('post_property')), // <--- Localized
      ),
    );
  }
}