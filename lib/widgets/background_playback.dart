import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/theme.dart';

/// Android 13+ only shows the media notification (and so treats the app as a
/// proper background music player) if notifications are allowed. Without it,
/// Android 17 / Samsung battery optimisation freeze the app when the screen
/// locks. We ask once, with a short explanation, the first time Play is
/// pressed.
Future<void> ensureBackgroundPlayback(BuildContext context) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    final status = await Permission.notification.status;
    if (status.isGranted || status.isLimited) return;

    if (status.isPermanentlyDenied) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: const Text('Allow notifications so the radio keeps playing when your screen locks.'),
        action: SnackBarAction(label: 'SETTINGS', onPressed: openAppSettings),
      ));
      return;
    }

    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.lock_clock_rounded, color: AppColors.orange, size: 36),
        title: const Text('Keep listening with the screen off'),
        content: const Text(
          'Allow notifications so the radio keeps playing when your phone locks. '
          'You also get play and pause controls on your lock screen.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Continue')),
        ],
      ),
    );
    if (ok == true) await Permission.notification.request();
  } catch (_) {
    // Never block playback because of a permission check.
  }
}

/// Settings card explaining how to keep playback running in the background,
/// with shortcuts to the app's notification and battery settings.
class BackgroundPlaybackTile extends StatelessWidget {
  const BackgroundPlaybackTile({super.key});

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.battery_charging_full_rounded, color: AppColors.orangeText),
            SizedBox(width: 8),
            Expanded(child: Text('Playing with the screen off', style: TextStyle(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 6),
          const Text(
            'If the radio stops when your phone locks: in App settings, allow Notifications, '
            'then set Battery to "Unrestricted".',
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: openAppSettings,
            icon: const Icon(Icons.settings_rounded),
            label: const Text('Open app settings'),
          ),
        ]),
      ),
    );
  }
}
