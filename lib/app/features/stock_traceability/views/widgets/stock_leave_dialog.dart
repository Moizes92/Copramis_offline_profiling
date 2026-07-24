import 'package:flutter/material.dart';

enum StockLeaveChoice { keepEditing, discard, saveDraft }

Future<StockLeaveChoice> showStockLeaveDialog(BuildContext context) async {
  return await showDialog<StockLeaveChoice>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Leave this event?'),
          content: const Text(
            'Save your progress as a draft, or discard these changes.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, StockLeaveChoice.keepEditing),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, StockLeaveChoice.discard),
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, StockLeaveChoice.saveDraft),
              child: const Text('Save draft'),
            ),
          ],
        ),
      ) ??
      StockLeaveChoice.keepEditing;
}
