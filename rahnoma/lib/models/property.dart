// lib/models/property.dart

import 'package:cloud_firestore/cloud_firestore.dart';

class Property {
  final String id;
  final String ownerId;
  final String type; // 'rent' | 'pledge' | 'sale' (Transaction Type)
  final String title;
  final String description;
  final int price;
  final String province;
  final String city;
  final double? lat;
  final double? lng;
  final List<String> images;
  final DateTime createdAt;
  final DateTime? featuredUntil;
  final String? phone;
  final bool isOwnerVerified;

  // --- NEW FIELDS ---
  final String propertyType; // 'land', 'house', 'appartment', etc.
  final int? numRooms;
  final int? numKitchens;
  final int? numToilets;
  final int? floor;


  final String status;
  
  final String? rentPeriod; // 'monthly', 'yearly', etc.

  Property({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.title,
    required this.description,
    required this.price,
    required this.province,
    required this.city,
    required this.images,
    required this.createdAt,
    this.rentPeriod,
    this.lat,
    this.lng,
    this.featuredUntil,
    this.phone,
    // --- NEW FIELDS ---
    required this.propertyType,
    required this.isOwnerVerified,

    this.numRooms,
    this.numKitchens,
    this.numToilets,
    this.floor,
    this.status = 'active'
    
  });

  /// Firestore -> Model
  factory Property.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Property(
      id: doc.id,
      ownerId: (d['ownerId'] ?? '') as String,
      type: (d['type'] ?? '') as String,
      title: (d['title'] ?? '') as String,
      description: (d['description'] ?? '') as String,
      price: (d['price'] is int)
          ? d['price'] as int
          : (d['price'] as num? ?? 0).toInt(),
      province: (d['province'] ?? '') as String,
      city: (d['city'] ?? '') as String,
      lat: (d['lat'] as num?)?.toDouble(),
      lng: (d['lng'] as num?)?.toDouble(),
      images: (d['images'] as List?)?.cast<String>() ?? const [],
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      featuredUntil: (d['featuredUntil'] as Timestamp?)?.toDate(),
      phone: (d['phone'] as String?)?.trim(),
      // --- NEW FIELDS ---
      propertyType: (d['propertyType'] ?? 'house') as String,
      numRooms: (d['numRooms'] as num?)?.toInt(),
      numKitchens: (d['numKitchens'] as num?)?.toInt(),
      numToilets: (d['numToilets'] as num?)?.toInt(),
      floor: (d['floor'] as num?)?.toInt(),
      isOwnerVerified: (d['isOwnerVerified'] as bool? ?? false),
      rentPeriod: d['rentPeriod'] as String?,
      status: d['status'] ?? 'active',
    );
  }

  /// Model -> Firestore
  Map<String, dynamic> toMap() {
    return {
      'ownerId': ownerId,
      'type': type,
      'title': title,
      'description': description,
      'price': price,
      'province': province,
      'city': city,
      'lat': lat,
      'lng': lng,
      'images': images,
      'createdAt': Timestamp.fromDate(createdAt),
      if (featuredUntil != null)
        'featuredUntil': Timestamp.fromDate(featuredUntil!),
      if (phone != null) 'phone': phone,
      // --- NEW FIELDS ---
      'propertyType': propertyType,
      'numRooms': numRooms,
      'numKitchens': numKitchens,
      'numToilets': numToilets,
      'floor': floor,
      'status': status,
      if (rentPeriod != null) 'rentPeriod': rentPeriod,
    };
  }
}