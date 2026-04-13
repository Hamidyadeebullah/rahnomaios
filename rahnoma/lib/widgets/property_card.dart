// lib/widgets/property_card.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/property.dart';
import '../services/user_service.dart';
import '../screens/property_detail_screen.dart';
import 'image_carousel.dart'; 
import '../services/property_service.dart';
import '../screens/edit_property_screen.dart';
import '../i18n/app_localizations.dart';
import '../services/currency_service.dart';
import 'report_dialog.dart';
import '../services/share_helper.dart'; 

class PropertyCard extends StatelessWidget {
  final Property property;
  final bool isOwnerView;

  const PropertyCard({
    Key? key,
    required this.property,
    this.isOwnerView = false,
  }) : super(key: key);

  // --- UPDATE STATUS LOGIC ---
  Future<void> _updateStatus(BuildContext context, String newStatus) async {
    final loc = AppLocalizations.of(context)!;
    try {
      await FirebaseFirestore.instance
          .collection('properties')
          .doc(property.id)
          .update({'status': newStatus});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.get('status_updated') ?? 'Status Updated')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${loc.get('error')}: $e')),
      );
    }
  }

  // --- STATUS COLORS ---
  Color _getStatusColor(String status) {
    switch (status) {
      case 'sold':
        return Colors.red;
      case 'rented':
        return Colors.orange;
      case 'pledged':
        return Colors.purple;
      default:
        return Colors.blue;
    }
  }

  // --- HELPER FOR MENU ITEMS ---
  Widget _buildMenuItem(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Text(text, style: TextStyle(color: color)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final currentLang = loc.locale.languageCode;

    // --- PRICE SUFFIX LOGIC ---
    String priceSuffix = '';
    if (property.type == 'rent') {
      switch (property.rentPeriod) {
        case 'daily':
          priceSuffix = loc.get('per_day') ?? '';
          break;
        case 'yearly':
          priceSuffix = loc.get('per_year') ?? '';
          break;
        case 'monthly':
        default:
          priceSuffix = loc.get('per_month') ?? '';
          break;
      }
    }
    // -----------------------------------

    final bool isOwnerVerified = property.isOwnerVerified;
    
    // Check if property is inactive
    final bool isInactive = property.status != 'active';

    return Material(
      elevation: 1,
      borderRadius: BorderRadius.circular(16),
      color: theme.cardColor,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PropertyDetailScreen(
                property: property,
                isOwnerVerified: isOwnerVerified,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- IMAGE SECTION WITH STATUS OVERLAY ---
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: ColorFiltered(
                      // Darken image if inactive
                      colorFilter: isInactive
                          ? ColorFilter.mode(
                              Colors.black.withOpacity(0.6), BlendMode.darken)
                          : const ColorFilter.mode(
                              Colors.transparent, BlendMode.dst),
                      child: ImageCarousel(images: property.images),
                    ),
                  ),
                ),
                
                // Status Badge
                if (isInactive)
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        decoration: BoxDecoration(
                          color: _getStatusColor(property.status).withOpacity(0.9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Text(
                          (loc.get(property.status) ?? property.status).toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Content
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left: Title + location + date
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title + BADGE
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                property.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  decoration: isInactive
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            if (isOwnerVerified)
                              Icon(
                                Icons.verified,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // Location
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 16),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${loc.get(property.city)}, ${loc.get(property.province)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // Date (AFGHAN CALENDAR)
                        Text(
                          _AfghanDateUtils.format(
                              property.createdAt, currentLang),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.black45,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Right: Price + menu
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // --- PRICE DISPLAY ---
                      ValueListenableBuilder<String>(
                        valueListenable: CurrencyService(),
                        builder: (context, currency, _) {
                          final formattedPrice = CurrencyService().format(property.price);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isInactive 
                                  ? Colors.grey[300] 
                                  : Colors.deepPurple.withOpacity(.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isInactive 
                                    ? Colors.transparent 
                                    : Colors.deepPurple.withOpacity(.25),
                              ),
                            ),
                            child: Text(
                              '$formattedPrice $priceSuffix',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isInactive ? Colors.grey[600] : Colors.black,
                              ),
                            ),
                          );
                        },
                      ),
                      
                      const SizedBox(height: 6),
                      
                      // --- POPUP MENU ---
                      PopupMenuButton<String>(
                        itemBuilder: (context) {
                          if (isOwnerView) {
                            return [
                              // --- STATUS OPTIONS ---
                              if (property.status != 'active')
                                PopupMenuItem(
                                  value: 'mark_active',
                                  child: _buildMenuItem(
                                      Icons.check_circle_outline,
                                      loc.get('mark_active') ?? 'Mark Active',
                                      Colors.green),
                                ),
                              if (property.status != 'sold')
                                PopupMenuItem(
                                  value: 'mark_sold',
                                  child: _buildMenuItem(
                                      Icons.monetization_on_outlined,
                                      loc.get('mark_sold') ?? 'Mark Sold',
                                      Colors.red),
                                ),
                              if (property.status != 'rented')
                                PopupMenuItem(
                                  value: 'mark_rented',
                                  child: _buildMenuItem(
                                      Icons.vpn_key_outlined,
                                      loc.get('mark_rented') ?? 'Mark Rented',
                                      Colors.orange),
                                ),
                              if (property.status != 'pledged')
                                PopupMenuItem(
                                  value: 'mark_pledged',
                                  child: _buildMenuItem(
                                      Icons.handshake_outlined,
                                      loc.get('mark_pledged') ?? 'Mark Pledged',
                                      Colors.purple),
                                ),
                              const PopupMenuDivider(),
                              // -----------------------

                              PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.edit_outlined),
                                      const SizedBox(width: 8),
                                      Text(loc.get('edit') ?? 'Edit'),
                                    ],
                                  )),
                              PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.delete_outline,
                                          color: Colors.red),
                                      const SizedBox(width: 8),
                                      Text(loc.get('delete') ?? 'Delete',
                                          style: const TextStyle(
                                              color: Colors.red)),
                                    ],
                                  )),
                            ];
                          } else {
                            // --- PUBLIC OPTIONS ---
                            return [
                              PopupMenuItem(
                                value: 'save',
                                child: Text(loc.get('save') ?? 'Save'),
                              ),
                              PopupMenuItem(
                                  value: 'share',
                                  child: Text(loc.get('share') ?? 'Share')),
                              PopupMenuItem(
                                  value: 'report',
                                  child: Text(loc.get('report') ?? 'Report')),
                            ];
                          }
                        },
                        onSelected: (v) async {
                          if (isOwnerView) {
                            // Handle Status Changes
                            if (v == 'mark_active') {
                              _updateStatus(context, 'active');
                            } else if (v == 'mark_sold') {
                              _updateStatus(context, 'sold');
                            } else if (v == 'mark_rented') {
                              _updateStatus(context, 'rented');
                            } else if (v == 'mark_pledged') {
                              _updateStatus(context, 'pledged');
                            }
                            // Handle Edit/Delete
                            else if (v == 'edit') {
                              Navigator.push(context,
                                  MaterialPageRoute(builder: (_) {
                                return EditPropertyScreen(property: property);
                              }));
                            } else if (v == 'delete') {
                              await _deleteProperty(context, property.id);
                            }
                          } else {
                            // Calculate price for sharing
                            final currentPrice = CurrencyService().format(property.price);
                            final sharePriceText = '$currentPrice $priceSuffix';
                            
                            await _handlePublicActions(
                                context, v, sharePriceText);
                          }
                        },
                        icon: const Icon(Icons.more_vert),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteProperty(
      BuildContext context, String propertyId) async {
    final loc = AppLocalizations.of(context)!;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.get('delete_property_confirm') ?? 'Delete Property?'),
        content: Text(loc.get('delete_property_msg') ?? 'This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc.get('cancel') ?? 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: Text(loc.get('delete') ?? 'Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        await PropertyService().deleteProperty(propertyId);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(loc.get('success') ?? 'Success')),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${loc.get('error')}: $e')),
        );
      }
    }
  }

  // ===========================================================================
  // GUEST-SAFE PUBLIC ACTIONS
  // ===========================================================================
  Future<void> _handlePublicActions(
      BuildContext context, String v, String priceText) async {
    final loc = AppLocalizations.of(context)!;
    final user = FirebaseAuth.instance.currentUser;
    
    // Check if the user is a ghost (Anonymous) or completely null
    final isGuest = user == null || user.isAnonymous;

    // Helper to show the "Soft Wall" Dialog
    void showAuthDialog(String message) {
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
                Navigator.pop(ctx);
                await FirebaseAuth.instance.signOut();
                if (!context.mounted) return;
                // --- INSTANT NAVIGATION TO AUTH SCREEN ---
                Navigator.pushNamedAndRemoveUntil(context, '/auth', (route) => false);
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

    // --- SAVE LOGIC ---
    if (v == 'save') {
      if (isGuest) {
        showAuthDialog(loc.get('guest_restriction_msg') ?? 'Please create a free account to save favorites.');
        return;
      }

      final img =
          (property.images.isNotEmpty) ? property.images.first : null;
      final nowSaved = await UserService().toggleSaved(
        propertyId: property.id,
        title: property.title,
        city: property.city,
        province: property.province,
        price: property.price,
        type: property.type,
        imageUrl: img,
        createdAt: property.createdAt,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nowSaved
                  ? (loc.get('saved_favorites') ?? 'Added to Favorites')
                  : (loc.get('removed_favorites') ?? 'Removed from Favorites'),
            ),
          ),
        );
      }
    }
    // --- SHARE LOGIC ---
    else if (v == 'share') {
      // Guests CAN share! We don't block this.
      await ShareHelper.shareProperty(
        context: context,
        property: property,
        priceText: priceText,
      );
    }
    // --- REPORT LOGIC ---
    else if (v == 'report') {
      if (isGuest) {
        showAuthDialog(loc.get('sign_in_to_report') ?? 'Please create a free account to report properties.');
        return;
      }

      final bool? success = await showDialog<bool>(
        context: context,
        builder: (_) => ReportDialog(
          propertyId: property.id,
          propertyTitle: property.title,
          propertyOwnerId: property.ownerId,
        ),
      );

      if (success == true && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.get('report_thanks') ?? 'Thanks for reporting.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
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
        'وری', 'غویی', 'غبرګولی', 'چونګاښ', 'زمری', 'وږی',
        'تله', 'لړم', 'لیندۍ', 'مرغومی', 'سلواغه', 'کب'
      ];
      if (jMonth >= 1 && jMonth <= 12) monthName = psMonths[jMonth - 1];
    } else {
      const faMonths = [
        'حمل', 'ثور', 'جوزا', 'سرطان', 'اسد', 'سنبله',
        'میزان', 'عقرب', 'قوس', 'جدی', 'دلو', 'حوت'
      ];
      if (jMonth >= 1 && jMonth <= 12) monthName = faMonths[jMonth - 1];
    }
    return '$jDay $monthName $jYear';
  }

  static List<int> _gregorianToJalali(int gy, int gm, int gd) {
    List<int> gDays = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    int gy2 = (gm > 2) ? (gy + 1) : gy;
    int days = 355666 + (365 * gy) + ((gy2 + 3) ~/ 4) - ((gy2 + 99) ~/ 100) + ((gy2 + 399) ~/ 400) + gd;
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