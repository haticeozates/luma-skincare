import 'package:flutter/material.dart';

/// Asks before anything is deleted. Returns true only when the user taps the
/// confirm button; closing the dialog or "Vazgeç" changes nothing.
Future<bool> confirmDeletion(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = 'Sil',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
