import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final String displayName;
  final String firstName;
  final String surname;
  final String phoneNumber;
  final String photoURL;
  final String provider;
  final bool isVerified; // Fixes the "isVerified" error
  final DateTime? createdAt;

  UserModel({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.firstName,
    required this.surname,
    required this.phoneNumber,
    required this.photoURL,
    required this.provider,
    this.isVerified = false,
    this.createdAt,
  });

  // Convert from Firestore Document
  factory UserModel.fromMap(Map<String, dynamic> data, String documentId) {
    return UserModel(
      uid: documentId,
      email: data['email'] ?? '',
      displayName: data['displayName'] ?? '',
      firstName: data['firstName'] ?? '',
      surname: data['surname'] ?? '',
      phoneNumber: data['phoneNumber'] ?? '',
      photoURL: data['photoURL'] ?? '',
      provider: data['provider'] ?? '',
      isVerified: data['isVerified'] ?? false,
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'displayName': displayName,
      'firstName': firstName,
      'surname': surname,
      'phoneNumber': phoneNumber,
      'photoURL': photoURL,
      'provider': provider,
      'isVerified': isVerified,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
    };
  }

  // CopyWith helper (Optional but useful)
  UserModel copyWith({bool? isVerified}) {
    return UserModel(
      uid: this.uid,
      email: this.email,
      displayName: this.displayName,
      firstName: this.firstName,
      surname: this.surname,
      phoneNumber: this.phoneNumber,
      photoURL: this.photoURL,
      provider: this.provider,
      createdAt: this.createdAt,
      isVerified: isVerified ?? this.isVerified,
    );
  }
}
