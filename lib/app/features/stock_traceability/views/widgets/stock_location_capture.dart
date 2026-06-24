import 'package:flutter/material.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';

class StockLocationCapture extends StatelessWidget {
  const StockLocationCapture({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.isCapturing,
    required this.onCapture,
  });

  final double? latitude;
  final double? longitude;
  final bool isCapturing;
  final VoidCallback? onCapture;

  bool get _hasCoordinates => latitude != null && longitude != null;

  @override
  Widget build(BuildContext context) {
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
          Icon(
            _hasCoordinates
                ? Icons.location_on_rounded
                : Icons.location_searching_rounded,
            color: _hasCoordinates ? AppColors.success : AppTheme.textSecondary,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _hasCoordinates
                  ? '${latitude!.toStringAsFixed(6)}, ${longitude!.toStringAsFixed(6)}'
                  : 'No coordinates captured',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _hasCoordinates
                    ? AppTheme.textPrimary
                    : Colors.grey.shade600,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: isCapturing ? null : onCapture,
            icon: isCapturing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    _hasCoordinates
                        ? Icons.refresh_rounded
                        : Icons.my_location_rounded,
                    size: 17,
                  ),
            label: Text(_hasCoordinates ? 'Refresh' : 'Capture'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
