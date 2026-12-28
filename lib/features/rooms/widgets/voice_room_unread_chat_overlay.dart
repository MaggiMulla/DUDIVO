import 'package:flutter/material.dart';

/// A lightweight transparent unread-chat indicator for use while someone is
/// actively participating in a Voice Room.
///
/// It deliberately does not own message state. The parent room UI supplies
/// the unread count and decides when the overlay should be visible.
class VoiceRoomUnreadChatOverlay extends StatelessWidget {
  final int unreadCount;
  final VoidCallback onTap;

  const VoiceRoomUnreadChatOverlay({
    super.key,
    required this.unreadCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (unreadCount <= 0) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final label = unreadCount > 99 ? '99+' : unreadCount.toString();

    return Semantics(
      button: true,
      label: '$unreadCount unread V.R chat messages',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.55),
              ),
              boxShadow: [
                BoxShadow(
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                  color: Colors.black.withValues(alpha: 0.10),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.mark_chat_unread_rounded,
                  size: 19,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  '$label unread',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
