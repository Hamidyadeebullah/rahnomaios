// lib/services/property_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/property.dart';

/// MVP-friendly Firestore service:
/// - Fetches the most-recent properties by createdAt (descending)
/// - Leaves filtering (type/city/price/search) to the UI to avoid composite indexes for now.
class PropertyService {
  final CollectionReference<Map<String, dynamic>> _raw =
      FirebaseFirestore.instance.collection('properties');

  /// Stream the most recent properties with a soft cap.
  /// Keep the limit sensible to avoid large reads on web.
  Stream<List<Property>> streamRecent({int limit = 30}) {
    // Only order by a single field to avoid composite index requirements.
    return _raw
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Property.fromDoc(d as DocumentSnapshot<Map<String, dynamic>>))
            .toList());
  }

  /// Optional: add helper to push a new property document (used by your create screen)
  Future<String> addProperty(Property p) async {
    final ref = await _raw.add(p.toMap());
    return ref.id;
  }

  /// Optional: update property (e.g., owner edits post)
  Future<void> updateProperty(String id, Map<String, dynamic> data) async {
    await _raw.doc(id).update(data);
  }

  /// Optional: delete property
  Future<void> deleteProperty(String id) async {
    await _raw.doc(id).delete();
  }

  // --- CRITICAL SYNC FUNCTION (FIXED) ---
  // This function finds all properties belonging to a specific user
  // and updates their 'isOwnerVerified' status to match the user's status.
  Future<void> updateUserPropertiesVerification(String userId, bool isVerified) async {
    try {
      // 1. FIX: Use 'ownerId' to find the user's posts
      // (Your database uses 'ownerId', not 'userId')
      final snapshot = await _raw.where('ownerId', isEqualTo: userId).get();

      if (snapshot.docs.isEmpty) return;

      // 2. Create a Batch operation to update all documents efficiently
      WriteBatch batch = FirebaseFirestore.instance.batch();

      for (var doc in snapshot.docs) {
        // 3. FIX: Update 'isOwnerVerified'
        // (Your database uses 'isOwnerVerified', not 'isVerified')
        batch.update(doc.reference, {'isOwnerVerified': isVerified});
      }

      // 4. Commit the batch to Firebase
      await batch.commit();
      print("Synced verification ($isVerified) for ${snapshot.docs.length} properties.");
      
    } catch (e) {
      print("Error syncing property verification: $e");
    }
  }
}