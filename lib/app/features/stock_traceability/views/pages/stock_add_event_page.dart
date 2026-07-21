import 'package:flutter/material.dart';

import '../../../../core/themes/app_theme.dart';
import '../../models/stock_models.dart';

/// Full-screen entry point for recording a stock event.
class StockAddEventPage extends StatelessWidget {
  const StockAddEventPage({super.key, required this.event});

  final StockEventType event;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        title: Text(event.eventName),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: const Center(child: Text('Stock event form is loading.')),
    );
  }
}
