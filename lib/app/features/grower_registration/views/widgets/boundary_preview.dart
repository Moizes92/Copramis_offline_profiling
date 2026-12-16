import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/themes/app_theme.dart';
import '../../../../shared/widgets/modals/modal_sheet.dart';

/// A read-only view of saved coordinates that needs neither tiles nor GPS.
class BoundaryPreviewButton extends StatelessWidget {
  const BoundaryPreviewButton({super.key, required this.points});

  final List<LatLng> points;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: points.isEmpty
        ? null
        : () => showCustomBottomSheet<void>(
            context: context,
            fixedHeight: MediaQuery.sizeOf(context).height * .72,
            child: BoundaryPreviewSheet(points: List.of(points)),
          ),
    icon: const Icon(Icons.visibility_outlined),
    label: const Text('View boundary'),
  );
}

class BoundaryPreviewSheet extends StatelessWidget {
  const BoundaryPreviewSheet({super.key, required this.points});

  final List<LatLng> points;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                'Farm boundary',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              Text(
                '${points.length} corners',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          Expanded(
            child: points.isEmpty
                ? const Center(child: Text('No boundary coordinates saved.'))
                : FlutterMap(
                    options: MapOptions(
                      initialCenter: points.first,
                      initialZoom: 18,
                      initialCameraFit: points.length > 1
                          ? CameraFit.bounds(
                              bounds: LatLngBounds.fromPoints(points),
                              padding: const EdgeInsets.all(48),
                              maxZoom: 20,
                            )
                          : null,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                      backgroundColor: const Color(0xFFF0F4F0),
                    ),
                    children: [
                      if (points.length >= 3)
                        PolygonLayer(
                          polygons: [
                            Polygon(
                              points: points,
                              color: AppTheme.primary.withValues(alpha: .18),
                              borderColor: AppTheme.primary,
                              borderStrokeWidth: 2,
                            ),
                          ],
                        )
                      else if (points.length == 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: points,
                              color: AppTheme.primary,
                              strokeWidth: 3,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          for (var i = 0; i < points.length; i++)
                            Marker(
                              point: points[i],
                              width: 24,
                              height: 24,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppTheme.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 128,
            child: ListView.builder(
              itemCount: points.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: SelectableText(
                        '${points[index].latitude.toStringAsFixed(6)}, '
                        '${points[index].longitude.toStringAsFixed(6)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
