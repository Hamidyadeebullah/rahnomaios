// lib/services/update_service.dart
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // Replaces dart:io to prevent web crashes
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateService {
  // Config: The key you created in Firebase
  static const _minVersionKey = 'min_required_version';

  /// Call this method in your main.dart or home screen initialization
  Future<void> checkVersion(BuildContext context) async {
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      
      // 1. Set settings to fetch fresh data
      await remoteConfig.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(minutes: 1),
        minimumFetchInterval: const Duration(hours: 1), // Cache for 1 hour
      ));

      // 2. Fetch and activate the latest values
      await remoteConfig.fetchAndActivate();

      // 3. Get the minimum version from Firebase
      final minVersionString = remoteConfig.getString(_minVersionKey);
      if (minVersionString.isEmpty) return; // No config found

      // 4. Get current app version
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionString = packageInfo.version;

      // 5. Compare versions
      if (_isUpdateRequired(currentVersionString, minVersionString)) {
        if (!context.mounted) return;
        _showUpdateDialog(context);
      }
    } catch (e) {
      debugPrint("Error checking update: $e");
    }
  }

  /// Returns true if currentVersion < minVersion
  bool _isUpdateRequired(String current, String min) {
    List<int> cParts = current.split('.').map(int.parse).toList();
    List<int> mParts = min.split('.').map(int.parse).toList();

    // Compare each part: Major, Minor, Patch
    for (int i = 0; i < mParts.length; i++) {
      // If current version is shorter (e.g. 1.0 vs 1.0.1), treat missing parts as 0
      int cPart = (i < cParts.length) ? cParts[i] : 0;
      int mPart = mParts[i];

      if (cPart < mPart) return true; // Current is lower -> Update needed
      if (cPart > mPart) return false; // Current is higher -> No update
    }
    return false; // They are equal
  }

  void _showUpdateDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false, // User CANNOT close this dialog by tapping outside
      builder: (context) {
        return PopScope(
          canPop: false, // Disables the back button (modern replacement for WillPopScope)
          child: AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Column(
              children: [
                Icon(Icons.system_update_alt_rounded, size: 48, color: Colors.blue),
                SizedBox(height: 16),
                Text('Update Required', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
                Text('بروزرسانی الزامی است', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text('اوسمهالول اړین دي', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            content: const SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'A new version of Rahnoma is available. Please update to continue using the app.',
                    textAlign: TextAlign.center,
                  ),
                  Divider(height: 24),
                  Text(
                    'نسخه جدید راهنما در دسترس است. لطفاً برای ادامه استفاده از برنامه، آن را بروزرسانی کنید.',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                  ),
                  Divider(height: 24),
                  Text(
                    'د راهنما نوې نسخه شتون لري. مهرباني وکړئ د اپلیکیشن کارولو ته دوام ورکولو لپاره یې اوسمهال کړئ.',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                  ),
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              FilledButton(
                onPressed: _launchStore,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56), // Makes button full width
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Update Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    Text('اکنون بروزرسانی کنید | اوس یې اوسمهال کړئ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _launchStore() async {
    const packageName = 'com.rahnoma.app'; 
    
    // Default URL (Android & Web Fallback)
    String url = 'https://play.google.com/store/apps/details?id=$packageName';
    
    // Switch to iOS URL if running on an iPhone/iPad
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      url = 'https://apps.apple.com/app/idYOUR_APPLE_ID'; // Change for iOS later
    }

    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }
}