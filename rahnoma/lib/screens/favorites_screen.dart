// lib/screens/favorites_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../widgets/app_drawer.dart';
import '../services/user_service.dart';
import '../models/property.dart';
import '../screens/property_detail_screen.dart';
import '../i18n/app_localizations.dart'; // <--- 1. Import Localization

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 2. Initialize Localization
    final loc = AppLocalizations.of(context)!;
    
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: Text(loc.get('my_favorites'))), // Localized
        drawer: const AppDrawer(),
        body: Center(child: Text(loc.get('not_signed_in'))), // Localized
      );
    }

    final favQuery = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('favorites')
        .orderBy('savedAt', descending: true);

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.get('my_favorites')), // Localized
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever),
            tooltip: loc.get('delete_all'), // Localized
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: Text(loc.get('delete_all_favorites')), // Localized
                  content: Text(loc.get('delete_all_msg')),     // Localized
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(loc.get('cancel'))), // Localized
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(loc.get('delete_all'))), // Localized
                  ],
                ),
              );
              if (ok == true) {
                await UserService().deleteAllFavorites();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(loc.get('successfully_deleted'))), // Localized
                  );
                }
              }
            },
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: favQuery.snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('${loc.get('error')}: ${snap.error}'));
          }
          final docs = snap.data?.docs ?? const [];
          if (docs.isEmpty) {
            return Center(child: Text(loc.get('no_favorites'))); // Localized
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final d = docs[i].data();
              final id = docs[i].id; // propertyId
              final title = d['title'] ?? '';
              final city = d['city'] ?? '';
              final province = d['province'] ?? '';
              final price = d['price'];
              final type = d['type'] ?? '';
              final img = d['imageUrl'] as String?;

              // Localized Price Logic (reusing logic or simple format)
              final priceText = type == 'rent' 
                  ? '\$$price${loc.get('per_month')}' 
                  : '\$$price';

              return Material(
                elevation: 1,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: img == null
                        ? Container(
                            width: 56,
                            height: 56,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.home_outlined),
                          )
                        : Image.network(img,
                            width: 56, height: 56, fit: BoxFit.cover),
                  ),
                  title:
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('$city, $province • $priceText'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: loc.get('delete'), // Localized "Remove/Delete"
                    onPressed: () async {
                      await UserService().deleteFavorite(id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(loc.get('removed'))), // Localized
                        );
                      }
                    },
                  ),
                  // --- ONTAP FUNCTION ---
                  onTap: () async {
                    // Show loading indicator
                    ScaffoldMessenger.of(context).showSnackBar(
                       SnackBar(
                          content: Text(loc.get('loading'))), // Localized
                    );

                    try {
                      // 1. Fetch the full Property document
                      final propDoc = await FirebaseFirestore.instance
                          .collection('properties')
                          .doc(id) // 'id' is the propertyId
                          .get();

                      if (!propDoc.exists) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                             SnackBar(
                                content:
                                    Text(loc.get('no_results'))), // "No results" or similar fallback
                          );
                        }
                        return;
                      }

                      // 2. Parse the Property
                      final property = Property.fromDoc(
                          propDoc as DocumentSnapshot<Map<String, dynamic>>);

                      // 3. Fetch the owner's verification status
                      bool isOwnerVerified = false;
                      if (property.ownerId.isNotEmpty) {
                        final ownerDoc = await FirebaseFirestore.instance
                            .collection('users')
                            .doc(property.ownerId)
                            .get();
                        if (ownerDoc.exists) {
                          isOwnerVerified =
                              ownerDoc.data()?['isVerified'] as bool? ?? false;
                        }
                      }

                      // 4. Navigate
                      if (context.mounted) {
                        // Hide the loading snackbar
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PropertyDetailScreen(
                              property: property,
                              isOwnerVerified: isOwnerVerified,
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text('${loc.get('error')}: $e')), // Localized
                        );
                      }
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}