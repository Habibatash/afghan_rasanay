import 'package:flutter/material.dart' hide Text;
import 'package:permission_handler/permission_handler.dart';

import 'app_utils.dart' show Text, tr, showAppSnackBar;

class AppPermissionService {
  AppPermissionService._();

  static Future<bool> request(
    BuildContext context,
    Permission permission,
  ) async {
    try {
      var status = await permission.status;
      if (status.isGranted) return true;
      if (status.isPermanentlyDenied || status.isRestricted) {
        await openSettings(context);
        return false;
      }

      status = await permission.request();
      if (status.isGranted) return true;
      if (status.isPermanentlyDenied || status.isRestricted) {
        await openSettings(context);
      } else if (context.mounted) {
        showAppSnackBar(context, tr('اجازه ورنه کړل شوه.'));
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(context, tr('د اجازې حالت معلوم نه شو.'));
      }
    }
    return false;
  }

  static Future<void> openSettings(BuildContext context) async {
    if (!context.mounted) return;
    final shouldOpen = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('اجازې ته اړتیا ده')),
        content: Text(
          tr('دا اجازه بنده ده. د موبایل امستنې پرانیزئ او اجازه فعاله کړئ.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('وروسته')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('امستنو ته لاړ شئ')),
          ),
        ],
      ),
    );
    if (shouldOpen == true) await openAppSettings();
  }
}
