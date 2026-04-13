// lib/services/user_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// RELATIVE IMPORTS
import '../models/user_model.dart';
import 'property_service.dart';

class UserService {
  final _users = FirebaseFirestore.instance.collection('users');

  Future<void> createUserIfMissing(User user) async {
    final ref = _users.doc(user.uid);
    final snap = await ref.get();
    if (!snap.exists) {
      
      // --- ROBUST NAME PARSING (New Logic) ---
      String firstName = '';
      String surname = '';
      final displayName = user.displayName?.trim();

      if (displayName != null && displayName.isNotEmpty) {
        final parts = displayName.split(' ');
        if (parts.length >= 2) {
          // Join all but the last word for the first name
          firstName = parts.sublist(0, parts.length - 1).join(' ');
          surname = parts.last;
        } else {
          // If only one word, use it as the first name
          firstName = displayName;
        }
      }
      // ---------------------------------------

      await ref.set({
        // FIX: Include firstName and surname for robust profile editing
        'firstName': firstName, 
        'surname': surname,
        // -------------------------------------------------------------
        'displayName': user.displayName ?? '',
        'email': user.email ?? '',
        // Use user.phoneNumber as the primary source, defaulting to empty string
        'phoneNumber': user.phoneNumber ?? '', 
        'photoURL': user.photoURL ?? '',
        'provider': user.providerData.isNotEmpty ? user.providerData.first.providerId : '',
        'createdAt': FieldValue.serverTimestamp(),
        // FIX: Initialize isVerified field for new users
        'isVerified': false,
      });
    }
  }

  // --- AUTOMATION FUNCTION ---
  // This function is required to save the profile and trigger the sync.
  Future<void> updateUserProfile(UserModel user) async {
    try {
      // 1. Update the User Document in 'users' collection
      await _users.doc(user.uid).update(user.toMap());

      // 2. AUTOMATION FIX: 
      // Immediately trigger the property sync.
      // This ensures that if you change isVerified to 'true' OR 'false', 
      // all their posts update instantly without extra steps.
      PropertyService propertyService = PropertyService();
      await propertyService.updateUserPropertiesVerification(user.uid, user.isVerified);

    } catch (e) {
      print("Error updating user profile: $e");
      throw e;
    }
  }

  // --- MISSING FUNCTION ADDED HERE ---
  // This fetches the list of users for your Admin Screen
  Future<List<UserModel>> getUsers() async {
    try {
      QuerySnapshot snapshot = await _users.get();
      return snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    } catch (e) {
      print(e);
      return [];
    }
  }

  // --- MISSING FUNCTION ADDED HERE ---
  Future<List<UserModel>> searchUsers(String query) async {
    try {
      QuerySnapshot snapshot = await _users
          .where('displayName', isGreaterThanOrEqualTo: query)
          .where('displayName', isLessThan: query + 'z')
          .get();
      return snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    } catch (e) {
      print(e);
      return [];
    }
  }

  // ---------- Favorites ----------
  CollectionReference<Map<String, dynamic>> _favCol(String uid) =>
      _users.doc(uid).collection('favorites');

  /// Toggle save/unsave. Returns true if saved now, false if removed.
  Future<bool> toggleSaved({
    required String propertyId,
    required String title,
    required String city,
    required String province,
    required int price,
    required String type,
    required String? imageUrl,
    required DateTime createdAt,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Not signed in');
    }
    final fav = _favCol(user.uid).doc(propertyId);
    final snap = await fav.get();
    if (snap.exists) {
      await fav.delete();
      return false;
    } else {
      await fav.set({
        'propertyId': propertyId,
        'title': title,
        'city': city,
        'province': province,
        'price': price,
        'type': type,
        'imageUrl': imageUrl,
        'createdAt': Timestamp.fromDate(createdAt),
        'savedAt': FieldValue.serverTimestamp(),
      });
      return true;
    }
  }

  Future<void> deleteFavorite(String propertyId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await _favCol(user.uid).doc(propertyId).delete();
  }

  Future<void> deleteAllFavorites() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final q = await _favCol(user.uid).get();
    final batch = FirebaseFirestore.instance.batch();
    for (final d in q.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }
}