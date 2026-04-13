import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/property.dart';
import '../screens/property_detail_screen.dart';

class DeepLinkService {
  // Singleton pattern so we only ever have one instance of this service
  static final DeepLinkService _instance = DeepLinkService._internal();
  factory DeepLinkService() => _instance;
  DeepLinkService._internal();

  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  // This magic key lets us change screens from outside of a Widget!
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  void initDeepLinks() async {
    _appLinks = AppLinks();

    // 1. Handle link when app is completely closed (Cold Start)
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handleUri(initialUri);
      }
    } catch (e) {
      debugPrint('Failed to get initial link: $e');
    }

    // 2. Handle link when app is already open in the background (Warm Start)
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleUri(uri);
    }, onError: (err) {
      debugPrint('Deep Link Stream Error: $err');
    });
  }

  Future<void> _handleUri(Uri uri) async {
    // Check if it's our share link and has an ID attached
    if (uri.path.contains('/share.html') && uri.queryParameters.containsKey('id')) {
      final propertyId = uri.queryParameters['id']!;
      await _navigateToProperty(propertyId);
    }
  }

  Future<void> _navigateToProperty(String propertyId) async {
    try {
      // Show a loading indicator if needed, but usually it's fast enough
      final doc = await FirebaseFirestore.instance.collection('properties').doc(propertyId).get();
      
      if (doc.exists && doc.data() != null) {
        // TODO: Ensure this matches your Property model's constructor! 
        // It might be Property.fromMap(doc.data()!, doc.id) depending on your setup.
        final property = Property.fromDoc(doc); 

        // Navigate to the detail screen!
        if (navigatorKey.currentState != null) {
          navigatorKey.currentState!.push(
            MaterialPageRoute(
              builder: (_) => PropertyDetailScreen(
                property: property,
                isOwnerVerified: property.isOwnerVerified, 
              ),
            ),
          );
        }
      } else {
        debugPrint('Property not found in database');
      }
    } catch (e) {
      debugPrint('Error fetching shared property: $e');
    }
  }

  void dispose() {
    _linkSubscription?.cancel();
  }
}