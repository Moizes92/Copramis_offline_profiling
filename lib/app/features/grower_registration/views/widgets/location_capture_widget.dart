import 'package:flutter/material.dart';
import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/shared/services/location_service.dart';

/// Widget for capturing GPS coordinates
class LocationCaptureWidget extends StatefulWidget {
  final Function(double latitude, double longitude) onLocationCaptured;

  const LocationCaptureWidget({super.key, required this.onLocationCaptured});

  @override
  State<LocationCaptureWidget> createState() => _LocationCaptureWidgetState();
}

class _LocationCaptureWidgetState extends State<LocationCaptureWidget> {
  double? _latitude;
  double? _longitude;
  bool _isCapturing = false;

  Future<void> _captureLocation() async {
    setState(() => _isCapturing = true);

    final result = await LocationService.getCurrentLocation();

    setState(() => _isCapturing = false);

    if (!mounted) return;

    if (result.isSuccess) {
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
      widget.onLocationCaptured(result.latitude!, result.longitude!);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location captured successfully'),
          backgroundColor: AppTheme.primary,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error!),
          backgroundColor: AppColors.destructive,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.muted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: AppTheme.primary, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Farm Location',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          if (_latitude != null && _longitude != null) ...[
            const SizedBox(height: 12),
            _buildCoordinateRow('Latitude', _latitude!),
            const SizedBox(height: 8),
            _buildCoordinateRow('Longitude', _longitude!),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isCapturing ? null : _captureLocation,
              icon: _isCapturing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.my_location, size: 20),
              label: Text(
                _isCapturing
                    ? 'Capturing...'
                    : _latitude != null
                    ? 'Recapture Location'
                    : 'Capture Location',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoordinateRow(String label, double value) => Row(
    children: [
      Text(
        '$label: ',
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
      ),
      Text(
        value.toStringAsFixed(6),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    ],
  );
}
