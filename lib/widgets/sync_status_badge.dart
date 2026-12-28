import 'package:flutter/material.dart';

import '../models/ledger_data.dart';

class SyncStatusBadge extends StatelessWidget {
  final CloudSyncState state;
  final String message;
  final VoidCallback? onTap;

  const SyncStatusBadge({
    super.key,
    required this.state,
    required this.message,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    late Color bg;
    late Color fg;
    late IconData icon;

    switch (state) {
      case CloudSyncState.synced:
        bg = const Color(0xFF1F5B3D);
        fg = const Color(0xFFD6F5E3);
        icon = Icons.cloud_done_rounded;
        break;
      case CloudSyncState.pendingOffline:
      case CloudSyncState.syncing:
        bg = const Color(0xFF6B4C1A);
        fg = const Color(0xFFFFE7BE);
        icon = Icons.cloud_sync_rounded;
        break;
      case CloudSyncState.error:
        bg = const Color(0xFF7D251B);
        fg = const Color(0xFFFFDDD8);
        icon = Icons.cloud_off_rounded;
        break;
      case CloudSyncState.localOffline:
        bg = Colors.white.withAlpha(36);
        fg = Colors.white.withAlpha(235);
        icon = Icons.phone_android_rounded;
        break;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                message,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
