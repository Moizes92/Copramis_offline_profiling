import 'package:flutter/material.dart';

/// Exit confirmation dialog shown when user tries to exit registration
class ExitConfirmationDialog extends StatelessWidget {
  final VoidCallback onExit;

  const ExitConfirmationDialog({super.key, required this.onExit});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Discard registration?'),
      content: const Text(
        'Your unsaved changes will be discarded. Are you sure you want to leave?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            onExit();
          },
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Discard'),
        ),
      ],
    );
  }
}
