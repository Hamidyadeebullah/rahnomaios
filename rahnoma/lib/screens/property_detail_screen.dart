// lib/screens/property_detail_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show Factory;
import 'package:flutter/gestures.dart'
    show OneSequenceGestureRecognizer, EagerGestureRecognizer;
import 'package:intl/intl.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/property.dart';
import '../services/user_service.dart';
import '../i18n/app_localizations.dart';
import '../widgets/image_carousel.dart';
import '../services/currency_service.dart'; 
import '../services/share_helper.dart'; 

class PropertyDetailScreen extends StatefulWidget {
  final Property property;
  final bool isOwnerVerified;

  const PropertyDetailScreen({
    Key? key,
    required this.property,
    required this.isOwnerVerified,
  }) : super(key: key);

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  final Completer<GoogleMapController> _mapController =
      Completer<GoogleMapController>();
  bool _isFavorite = false;

  static const double _areaRadiusMeters = 100;

  @override
  void initState() {
    super.initState();
    _checkIfFavorited();
  }

  // ===========================================================================
  // REUSABLE SOFT WALL DIALOG
  // ===========================================================================
  void _showAuthDialog(String message) {
    final loc = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(loc.get('account_required') ?? 'Account Required'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              loc.get('cancel') ?? 'Cancel',
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx); // Close dialog
              // Pop back to the main screen, then sign out
              Navigator.of(context).popUntil((route) => route.isFirst);
              await FirebaseAuth.instance.signOut();
            },
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(loc.get('sign_up') ?? 'Sign Up'),
          ),
        ],
      ),
    );
  }

  Future<void> _checkIfFavorited() async {
    final user = FirebaseAuth.instance.currentUser;
    // --- GUEST FIX: Do not check database for ghost users! ---
    if (user == null || user.isAnonymous) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('favorites')
          .doc(widget.property.id)
          .get();

      if (mounted) {
        setState(() {
          _isFavorite = doc.exists;
        });
      }
    } catch (e) {
      debugPrint('Error checking favorite: $e');
    }
  }

  Future<void> _toggleFavorite() async {
    final user = FirebaseAuth.instance.currentUser;
    final loc = AppLocalizations.of(context)!;

    // --- GUEST FIX: Apply the Soft Wall! ---
    if (user == null || user.isAnonymous) {
      _showAuthDialog(loc.get('guest_restriction_msg') ?? 'Please create a free account to save favorites.');
      return;
    }

    setState(() {
      _isFavorite = !_isFavorite;
    });

    try {
      final img = widget.property.images.isNotEmpty
          ? widget.property.images.first
          : null;

      await UserService().toggleSaved(
        propertyId: widget.property.id,
        title: widget.property.title,
        city: widget.property.city,
        province: widget.property.province,
        price: widget.property.price,
        type: widget.property.type,
        imageUrl: img,
        createdAt: widget.property.createdAt,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isFavorite
                ? loc.get('saved_favorites') ?? 'Saved to Favorites'
                : loc.get('removed_favorites') ?? 'Removed from Favorites'),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isFavorite = !_isFavorite;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${loc.get('error')}: $e')),
        );
      }
    }
  }

  // --- HELPER: USES CURRENCY SERVICE ---
  String _getPriceText(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    
    // Convert and Format the price (USD or AFN)
    final formattedPrice = CurrencyService().format(widget.property.price);

    if (widget.property.type == 'rent') {
      switch (widget.property.rentPeriod) {
        case 'daily':
          return '$formattedPrice${loc.get('per_day') ?? '/day'}';
        case 'yearly':
          return '$formattedPrice${loc.get('per_year') ?? '/year'}';
        case 'monthly':
        default:
          return '$formattedPrice${loc.get('per_month') ?? '/month'}';
      }
    }
    return formattedPrice;
  }

  // --- SHARE FUNCTIONALITY (Refactored) ---
  Future<void> _shareProperty() async {
    // 1. Get the price based on currently selected currency
    final price = _getPriceText(context);

    // 2. Pass everything to our robust ShareHelper
    await ShareHelper.shareProperty(
      context: context,
      property: widget.property,
      priceText: price,
    );
  }
  // -------------------------------

  LatLng? get _latLng {
    final lat = widget.property.lat;
    final lng = widget.property.lng;
    if (lat == null || lng == null) return null;
    return LatLng(lat.toDouble(), lng.toDouble());
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _callPhone() async {
    final loc = AppLocalizations.of(context)!;
    final user = FirebaseAuth.instance.currentUser;

    // --- GUEST FIX: Apply the Soft Wall! ---
    if (user == null || user.isAnonymous) {
      _showAuthDialog(loc.get('sign_in_to_contact') ?? 'Please create a free account to contact the seller.');
      return;
    }

    final phone = widget.property.phone;
    if (phone == null || phone.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.get('location_not_provided') ?? 'Phone number not available')),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone.trim());

    try {
      final ok = await canLaunchUrl(uri);
      if (!ok) throw 'Could not launch $uri';

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw 'Launch failed';
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${loc.get('error')}: $e')),
      );
    }
  }

  Widget _buildDetailChip(BuildContext context, IconData icon, String label) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.outlineVariant.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color.primary),
          const SizedBox(width: 8),
          Text(
            label,
            style:
                theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final currentLang = loc.locale.languageCode;

    final p = widget.property;
    final theme = Theme.of(context);
    final color = theme.colorScheme;

    String capitalize(String s) =>
        s.isNotEmpty ? s[0].toUpperCase() + s.substring(1) : s;

    String getTranslated(String value) {
      final val = loc.get(value);
      return val == value ? capitalize(value) : val ?? value;
    }

    return Scaffold(
      backgroundColor: color.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.surface.withOpacity(0.9),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(),
            color: color.onSurface,
          ),
        ),
        title: Text(
          p.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          // --- SHARE BUTTON ---
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: color.surface.withOpacity(0.9),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              icon: const Icon(Icons.share_rounded),
              color: color.onSurface,
              onPressed: _shareProperty, // Sharing is allowed for guests!
            ),
          ),
          const SizedBox(width: 8),
          // --- FAVORITE BUTTON ---
          Container(
            margin: const EdgeInsets.fromLTRB(0, 8, 16, 8),
            decoration: BoxDecoration(
              color: color.surface.withOpacity(0.9),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              icon: Icon(
                _isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
              color: _isFavorite ? Colors.red : color.onSurface,
              onPressed: _toggleFavorite, // Protected by soft wall
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 100),
              children: [
                // ======= HERO IMAGE / CAROUSEL =======
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ImageCarousel(
                        images: p.images,
                        autoPlay: true,
                      ),
                    ),
                  ),
                ),

                // ======= HEADER =======
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: color.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                      border: Border.all(
                        color: color.outlineVariant.withOpacity(0.3),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title & meta
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: color.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      loc.get(p.type) ?? p.type, 
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: color.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (widget.isOwnerVerified)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8.0),
                                      child: Icon(
                                        Icons.verified,
                                        size: 20,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                p.title,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: color.primary.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.location_on_outlined,
                                      size: 16,
                                      color: color.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      // --- TRANSLATED CITY/PROVINCE ---
                                      '${getTranslated(p.city)}, ${getTranslated(p.province)}',
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                        color: color.onSurfaceVariant,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color:
                                          color.surfaceVariant.withOpacity(0.3),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.calendar_today_outlined,
                                      size: 16,
                                      color: color.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${loc.get('posted_on')} ${_AfghanDateUtils.format(p.createdAt, currentLang)}',
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: color.onSurfaceVariant
                                            .withOpacity(.8),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              // --- UPDATED PRICE DISPLAY ---
                              // Wrapped in ValueListenableBuilder for instant updates
                              ValueListenableBuilder<String>(
                                valueListenable: CurrencyService(),
                                builder: (context, _, __) {
                                  return FittedBox(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 10),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            color.primary.withOpacity(0.15),
                                            color.primary.withOpacity(0.08),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: color.primary.withOpacity(0.2),
                                        ),
                                      ),
                                      child: Text(
                                        _getPriceText(context), 
                                        style: theme.textTheme.headlineSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: color.primary,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ======= OVERVIEW =======
                _Section(
                  title: loc.get('overview') ?? 'Overview',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildDetailChip(
                            context,
                            Icons.home_work_outlined,
                            p.propertyType.isEmpty
                                ? 'N/A'
                                : getTranslated(p.propertyType), 
                          ),
                          if (p.propertyType == 'appartment' ||
                              p.propertyType == 'apartment') ...[
                            if (p.numRooms != null)
                              _buildDetailChip(
                                context,
                                Icons.bed_outlined,
                                '${p.numRooms} ${loc.get('rooms')}',
                              ),
                            if (p.numKitchens != null)
                              _buildDetailChip(
                                context,
                                Icons.kitchen_outlined,
                                '${p.numKitchens} ${loc.get('kitchens')}',
                              ),
                            if (p.numToilets != null)
                              _buildDetailChip(
                                context,
                                Icons.bathtub_outlined,
                                '${p.numToilets} ${loc.get('toilets')}',
                              ),
                            if (p.floor != null)
                              _buildDetailChip(
                                context,
                                Icons.stairs_outlined,
                                '${loc.get('floor')} ${p.floor}',
                              ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        p.description,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          height: 1.6,
                          color: color.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ======= LOCATION / MAP =======
                if (_latLng != null)
                  _Section(
                    title: loc.get('location') ?? 'Location',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_outlined,
                            size: 18, color: color.primary),
                        const SizedBox(width: 6),
                        Text(
                          '${getTranslated(p.city)}, ${getTranslated(p.province)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: color.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: color.outlineVariant.withOpacity(0.3),
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        height: 220,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            GoogleMap(
                              initialCameraPosition: CameraPosition(
                                target: _latLng!,
                                zoom: 14.5,
                              ),
                              circles: {
                                Circle(
                                  circleId: const CircleId('prop_area'),
                                  center: _latLng!,
                                  radius: _areaRadiusMeters,
                                  fillColor: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withOpacity(0.15),
                                  strokeWidth: 2,
                                  strokeColor: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withOpacity(0.5),
                                ),
                              },
                              markers: const <Marker>{},
                              mapType: MapType.normal,
                              myLocationButtonEnabled: false,
                              zoomControlsEnabled: false,
                              onMapCreated: (c) {
                                if (!_mapController.isCompleted) {
                                  _mapController.complete(c);
                                }
                              },
                              gestureRecognizers:
                                  <Factory<OneSequenceGestureRecognizer>>{
                                Factory<OneSequenceGestureRecognizer>(
                                  () => EagerGestureRecognizer(),
                                ),
                              },
                            ),
                            Positioned.fill(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => _MapScreen(
                                          latLng: _latLng!,
                                          title:
                                              '${getTranslated(p.city)}, ${getTranslated(p.province)}',
                                          radiusMeters: _areaRadiusMeters,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 12,
                              right: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.map_outlined,
                                        size: 16, color: color.primary),
                                    const SizedBox(width: 6),
                                    Text(
                                      loc.get('view_on_map') ?? 'View on Map',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  _Section(
                    title: loc.get('location') ?? 'Location',
                    child: Container(
                      decoration: BoxDecoration(
                        color: color.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: color.outlineVariant),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: color.surfaceVariant.withOpacity(0.3),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.location_off_outlined,
                                color: color.onSurfaceVariant),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              loc.get('location_not_provided') ?? 'No location provided.',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: color.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color.primary, color.primaryContainer],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _callPhone, // Protected by soft wall
                      borderRadius: BorderRadius.circular(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.phone,
                              color: color.onPrimary, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            loc.get('call_now') ?? 'Call Now',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: color.onPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _Section({
    Key? key,
    required this.title,
    required this.child,
    this.trailing,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: color.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: .2,
                      color: color.primary,
                    ),
                  ),
                ),
                const Spacer(),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: color.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: color.outlineVariant.withOpacity(0.3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.all(20),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _MapScreen extends StatefulWidget {
  final LatLng latLng;
  final String title;
  final double radiusMeters;

  const _MapScreen({
    Key? key,
    required this.latLng,
    required this.title,
    required this.radiusMeters,
  }) : super(key: key);

  @override
  State<_MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<_MapScreen> {
  final Completer<GoogleMapController> _controller =
      Completer<GoogleMapController>();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final loc = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: widget.latLng,
              zoom: 14.5,
            ),
            circles: {
              Circle(
                circleId: const CircleId('prop_area_full'),
                center: widget.latLng,
                radius: widget.radiusMeters,
                fillColor: color.primary.withOpacity(0.15),
                strokeWidth: 2,
                strokeColor: color.primary.withOpacity(0.5),
              ),
            },
            markers: const <Marker>{},
            myLocationButtonEnabled: true,
            zoomControlsEnabled: true,
            mapType: MapType.normal,
            onMapCreated: (c) {
              if (!_controller.isCompleted) {
                _controller.complete(c);
              }
            },
          ),
          Positioned(
            right: 16,
            bottom: 100,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'zoom_in',
                  onPressed: () async {
                    final GoogleMapController controller =
                        await _controller.future;
                    final currentZoom = await controller.getZoomLevel();
                    controller.animateCamera(
                      CameraUpdate.zoomTo(currentZoom + 1),
                    );
                  },
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'zoom_out',
                  onPressed: () async {
                    final GoogleMapController controller =
                        await _controller.future;
                    final currentZoom = await controller.getZoomLevel();
                    controller.animateCamera(
                      CameraUpdate.zoomTo(currentZoom - 1),
                    );
                  },
                  child: const Icon(Icons.remove),
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: color.primary),
                  const SizedBox(width: 6),
                  Text(
                    loc.get('approx_area') ?? 'Approximate Area',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- HELPER FOR AFGHANISTAN CALENDAR (SOLAR HIJRI) ---
class _AfghanDateUtils {
  static String format(DateTime date, String langCode) {
    if (langCode != 'ps' && langCode != 'fa') {
      return DateFormat.yMMMd().format(date);
    }

    final jDate = _gregorianToJalali(date.year, date.month, date.day);
    final jYear = jDate[0];
    final jMonth = jDate[1];
    final jDay = jDate[2];

    String monthName = '';
    if (langCode == 'ps') {
      const psMonths = [
        'وری',
        'غویی',
        'غبرګولی',
        'چونګاښ',
        'زمری',
        'وږی',
        'تله',
        'لړم',
        'لیندۍ',
        'مرغومی',
        'سلواغه',
        'کب'
      ];
      if (jMonth >= 1 && jMonth <= 12) monthName = psMonths[jMonth - 1];
    } else {
      const faMonths = [
        'حمل',
        'ثور',
        'جوزا',
        'سرطان',
        'اسد',
        'سنبله',
        'میزان',
        'عقرب',
        'قوس',
        'جدی',
        'دلو',
        'حوت'
      ];
      if (jMonth >= 1 && jMonth <= 12) monthName = faMonths[jMonth - 1];
    }
    return '$jDay $monthName $jYear';
  }

  static List<int> _gregorianToJalali(int gy, int gm, int gd) {
    List<int> gDays = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    int gy2 = (gm > 2) ? (gy + 1) : gy;
    int days = 355666 +
        (365 * gy) +
        ((gy2 + 3) ~/ 4) -
        ((gy2 + 99) ~/ 100) +
        ((gy2 + 399) ~/ 400) +
        gd;
    for (int i = 0; i < gm - 1; ++i) days += gDays[i];
    int jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    int jm = (days < 186) ? 1 + (days ~/ 31) : 7 + ((days - 186) ~/ 30);
    int jd = 1 + ((days < 186) ? (days % 31) : ((days - 186) % 30));
    return [jy, jm, jd];
  }
}