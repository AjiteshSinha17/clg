import 'package:flutter/material.dart';

import '../models/message.dart';
import '../utils/chat_moderation.dart';

/// Can this message still be edited? (own text message, within 2 minutes)
bool canEditMessage(Message message, bool isMe) =>
    isMe &&
    !message.isDeleted &&
    message.type == MessageType.text &&
    DateTime.now().difference(message.timestamp) < messageEditWindow;

/// Long-press menu for a chat message.
///  - My message: Edit (2 min), Delete for everyone
///  - Someone else's: Report, Block (when [onBlock] is given)
void showMessageActionsSheet(
  BuildContext context, {
  required Message message,
  required bool isMe,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
  VoidCallback? onReport,
  VoidCallback? onBlock,
  String blockLabel = 'Block user',
}) {
  if (message.isDeleted) return;
  final colorScheme = Theme.of(context).colorScheme;
  final editable = canEditMessage(message, isMe);

  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isMe && message.type == MessageType.text && onEdit != null)
            ListTile(
              enabled: editable,
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Edit message'),
              subtitle: editable
                  ? null
                  : const Text('Messages can be edited for 2 minutes after sending'),
              onTap: () {
                Navigator.pop(sheetContext);
                onEdit();
              },
            ),
          if (isMe && onDelete != null)
            ListTile(
              leading: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
              title: const Text(
                'Delete for everyone',
                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                onDelete();
              },
            ),
          if (!isMe && onReport != null)
            ListTile(
              leading: Icon(Icons.flag_rounded, color: colorScheme.error),
              title: Text('Report message', style: TextStyle(color: colorScheme.error)),
              onTap: () {
                Navigator.pop(sheetContext);
                onReport();
              },
            ),
          if (!isMe && onBlock != null)
            ListTile(
              leading: const Icon(Icons.block_rounded, color: Colors.redAccent),
              title: Text(
                blockLabel,
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                onBlock();
              },
            ),
        ],
      ),
    ),
  );
}

/// Ask why a message is being reported. Returns the reason, or null if cancelled.
Future<String?> askReportReason(BuildContext context) {
  const reasons = [
    'Abusive or hateful language',
    'Harassment or bullying',
    'Spam or scam',
    'Sexual content',
    'Something else',
  ];
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Report message'),
      children: [
        for (final r in reasons)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, r),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(r),
            ),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text('Cancel'),
          ),
        ),
      ],
    ),
  );
}

/// Confirm blocking someone. Returns true if confirmed.
Future<bool> confirmBlock(BuildContext context, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Block $name?'),
      content: const Text(
        "They won't be able to message you, and you won't see their messages "
        'in Public chat or Clubs. You can unblock any time.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Block'),
        ),
      ],
    ),
  );
  return ok == true;
}
