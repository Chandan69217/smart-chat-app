import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Centralized runtime permission helper covering every device capability:
/// Notifications, Camera, Microphone, Contacts, Photos/Gallery, and Location.
abstract final class PermissionService {
  static Future<bool> requestNotifications(BuildContext context) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return true;
    }

    // Explicitly invoke the native OS permission prompt on Android 13+ / iOS.
    var status = await Permission.notification.status;
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return true;
    }

    if (status.isPermanentlyDenied) {
      if (context.mounted) {
        await _showSettingsDialog(context, 'Notifications');
      }
      return false;
    }

    status = await Permission.notification.request();
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return true;
    }

    if (status.isPermanentlyDenied && context.mounted) {
      await _showSettingsDialog(context, 'Notifications');
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Notification permission denied. You can enable it later in Settings.',
          ),
        ),
      );
    }
    return false;
  }

  static Future<bool> requestCamera(BuildContext context) =>
      _request(
        context,
        permission: Permission.camera,
        title: 'Camera',
        rationale:
            'Allow camera access to make video calls and capture photos.',
      );

  static Future<bool> requestMicrophone(BuildContext context) =>
      _request(
        context,
        permission: Permission.microphone,
        title: 'Microphone',
        rationale:
            'Allow microphone access to place calls and record voice messages.',
      );

  static Future<bool> requestCallPermissions(
    BuildContext context, {
    required bool isVideo,
  }) async {
    final micOk = await requestMicrophone(context);
    if (!micOk) return false;
    if (isVideo && context.mounted) {
      return requestCamera(context);
    }
    return true;
  }

  static Future<bool> requestContacts(
    BuildContext context, {
    bool writeAccess = false,
  }) =>
      _request(
        context,
        permission: Permission.contacts,
        title: 'Contacts',
        rationale: writeAccess
            ? 'Allow contact access to save this contact to your phonebook.'
            : 'Allow contact access to show friends already on Candy and invite others.',
      );

  static Future<bool> requestCameraVideo(BuildContext context) async {
    final camOk = await requestCamera(context);
    if (!camOk) return false;
    if (context.mounted) {
      return requestMicrophone(context);
    }
    return true;
  }

  static Future<bool> requestPhotos(BuildContext context) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return true;
    if (Platform.isAndroid) {
      // Android 13+ uses granular READ_MEDIA_IMAGES or the system Photo Picker.
      final photos = await Permission.photos.status;
      if (photos.isGranted || photos.isLimited) return true;
      final req = await Permission.photos.request();
      if (req.isGranted || req.isLimited) return true;
      // Only fall back to legacy storage permission if photos isn't supported.
      final storage = await Permission.storage.status;
      if (storage.isGranted) return true;
      if (storage.isDenied) {
        final sReq = await Permission.storage.request();
        if (sReq.isGranted) return true;
      }
      if (context.mounted && req.isPermanentlyDenied) {
        await _showSettingsDialog(context, 'Photos & Media');
      }
      return false;
    }
    return _request(
      context,
      permission: Permission.photos,
      title: 'Photos & Gallery',
      rationale: 'Allow photo library access to share images and videos.',
    );
  }

  static Future<bool> requestVideos(BuildContext context) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return true;
    if (Platform.isAndroid) {
      final videos = await Permission.videos.status;
      if (videos.isGranted || videos.isLimited) return true;
      final req = await Permission.videos.request();
      if (req.isGranted || req.isLimited) return true;
      if (context.mounted && req.isPermanentlyDenied) {
        await _showSettingsDialog(context, 'Videos & Media');
      }
      return false;
    }
    return requestPhotos(context);
  }

  static Future<bool> requestLocation(BuildContext context) =>
      _request(
        context,
        permission: Permission.locationWhenInUse,
        title: 'Location',
        rationale:
            'Allow location access only when you choose to share your location in chat.',
      );

  static Future<bool> _request(
    BuildContext context, {
    required Permission permission,
    required String title,
    required String rationale,
  }) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return true;
    }

    var status = await permission.status;
    if (status.isGranted || status.isLimited) return true;

    if (status.isPermanentlyDenied || status.isRestricted) {
      if (context.mounted) {
        await _showSettingsDialog(context, title);
      }
      return false;
    }

    status = await permission.request();
    if (status.isGranted || status.isLimited) return true;

    if ((status.isPermanentlyDenied || status.isRestricted) &&
        context.mounted) {
      await _showSettingsDialog(context, title);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$title permission needed: $rationale')),
      );
    }
    return false;
  }

  static Future<void> _showSettingsDialog(
    BuildContext context,
    String title,
  ) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$title Permission Disabled'),
        content: Text(
          'Please enable $title permission in your device Settings to use this feature.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              openAppSettings();
              Navigator.pop(ctx);
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}
