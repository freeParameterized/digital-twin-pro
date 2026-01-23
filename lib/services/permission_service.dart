import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<void> requestAllPermissions() async {
    try {
      // Request microphone permission
      final micStatus = await Permission.microphone.request();
      if (micStatus.isGranted) {
        debugPrint('Microphone permission granted');
      } else {
        debugPrint('Microphone permission denied');
      }
      
      // Request storage permission (for Android < 13)
      if (await Permission.storage.isDenied) {
        final storageStatus = await Permission.storage.request();
        if (storageStatus.isGranted) {
          debugPrint('Storage permission granted');
        }
      }
      
    } catch (e) {
      debugPrint('Error requesting permissions: $e');
    }
  }
  
  static Future<bool> hasMicrophonePermission() async {
    final status = await Permission.microphone.status;
    return status.isGranted;
  }
}

