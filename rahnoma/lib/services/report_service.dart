// lib/services/report_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ReportService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> submitReport({
    required String propertyId,
    required String propertyTitle,
    required String propertyOwnerId,
    required String reason,
    String? description,
  }) async {
    final user = _auth.currentUser;
    
    // We allow anonymous reports, but if logged in, we track the ID
    final reporterId = user?.uid ?? 'anonymous';

    await _db.collection('reports').add({
      'propertyId': propertyId,
      'propertyTitle': propertyTitle, // Saved for easier reading in Admin Panel
      'propertyOwnerId': propertyOwnerId,
      'reporterId': reporterId,
      'reason': reason, // e.g., 'spam', 'scam', 'sold'
      'description': description ?? '',
      'createdAt': FieldValue.serverTimestamp(),
      'status': 'pending', // pending, reviewed, resolved, dismissed
    });
  }
}