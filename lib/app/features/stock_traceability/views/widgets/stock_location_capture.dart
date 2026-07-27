import 'package:flutter/material.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';

class StockLocationCapture extends StatelessWidget {
  const StockLocationCapture({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.isCapturing,
    this.error,
  });

  final double? latitude;
  final double? longitude;
  final bool isCapturing;
  final String? error;

  bool get _hasCoordinates => latitude != null && longitude != null;

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final color = _hasCoordinates
        ? AppColors.success
        : isCapturing
        ? AppColors.primary
        : error == null
        ? AppTheme.textSecondary
        : AppColors.destructive;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          if (isCapturing)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(_icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              status,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData get _icon {
    if (_hasCoordinates) return Icons.location_on_rounded;
    if (error != null) return Icons.location_off_rounded;
    return Icons.location_searching_rounded;
  }

  String get _status {
    if (isCapturing) return 'Capturing location...';
    if (_hasCoordinates) return 'Location captured';
    if (error != null) return 'Location unavailable';
    return 'Preparing location capture...';
  }
}
