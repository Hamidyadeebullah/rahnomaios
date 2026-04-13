import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/property.dart';
import '../i18n/app_localizations.dart';

class ShareHelper {
  static Future<void> shareProperty({
    required BuildContext context,
    required Property property,
    required String priceText,
  }) async {
    final loc = AppLocalizations.of(context)!;

    // 1. Universal Deep Link
    const myWebsite = 'https://rahnomaofficial.com';
    final deepLink = '$myWebsite/share.html?id=${property.id}';

    // 2. Formatted Message
    final text = '${loc.get('check_this_out')}\n\n'
        '${property.title}\n'
        '${loc.get('price')}: $priceText\n'
        '${loc.get('location')}: ${loc.get(property.city)}, ${loc.get(property.province)}\n\n'
        '$deepLink';

    // 3. Share Text Only (If no image)
    if (property.images.isEmpty) {
      await Share.share(text);
      return;
    }

    // Notify user of loading state
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(loc.get('loading')),
        duration: const Duration(seconds: 1),
      ),
    );

    File? tempFile;

    try {
      final imageUrl = property.images.first;
      final uri = Uri.parse(imageUrl);
      
      // Fetch image
      final response = await http.get(uri);

      // Validate HTTP Status
      if (response.statusCode == 200) {
        final tempDir = await getTemporaryDirectory();
        
        // Use timestamp to guarantee unique filename and avoid cache collisions
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final path = '${tempDir.path}/property_${property.id}_$timestamp.jpg';
        
        tempFile = File(path);

        // Async write to prevent UI jank
        await tempFile.writeAsBytes(response.bodyBytes);

        // Trigger native share sheet
        await Share.shareXFiles([XFile(path)], text: text);
      } else {
        // Fallback if server returns 404, 500, etc.
        await Share.share(text);
      }
    } on SocketException catch (_) {
      // Network error (e.g., no internet connection)
      // Fallback to text sharing silently
      await Share.share(text);
    } on FileSystemException catch (e) {
      // Storage error (e.g., disk full, no permissions)
      debugPrint('File System Error during share: $e');
      await Share.share(text);
    } catch (e) {
      // Generic fallback for any other unexpected errors
      debugPrint('Unknown Error during share: $e');
      await Share.share(text);
    } finally {
      // Clean up: Always delete the temporary file after sharing completes or fails
      if (tempFile != null && await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (e) {
          debugPrint('Failed to delete temp share file: $e');
        }
      }
    }
  }
}