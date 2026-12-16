import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/farm_boundary_capture_field.dart';
import 'package:copramis_tool/app/features/grower_registration/views/widgets/boundary_preview.dart';
import 'package:copramis_tool/app/features/grower_registration/views/widgets/farm_boundary_card.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _points = [
  BoundaryPoint(latitude: -6, longitude: 35),
  BoundaryPoint(latitude: -6, longitude: 35.001),
  BoundaryPoint(latitude: -6.001, longitude: 35.001),
  BoundaryPoint(latitude: -6.001, longitude: 35),
];

void main() {
  testWidgets('saved GPS and manual boundaries can be viewed without editing', (
    tester,
  ) async {
    for (final method in ['GPS_TRACE', 'MANUAL_ENTRY']) {
      var changes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FarmBoundaryCaptureField(
              value: FarmBoundaryCaptureValue(points: _points, method: method),
              onChanged: (_) => changes++,
            ),
          ),
        ),
      );
      await tester.tap(find.text('View boundary'));
      await tester.pumpAndSettle();
      expect(find.byType(BoundaryPreviewSheet), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      final polygon = tester.widget<PolygonLayer>(find.byType(PolygonLayer));
      expect(polygon.polygons.single.points, _points.map((p) => p.toLatLng()));
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
        hasLength(4),
      );
      expect(find.byType(TileLayer), findsNothing);
      expect(find.textContaining('-6.000000,'), findsWidgets);
      expect(changes, 0);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('boundary card reflects coordinates loaded while editing', (
    tester,
  ) async {
    Future<void> show(List<BoundaryPoint> points) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FarmBoundaryCard(points: points, onBoundaryChanged: (_) {}),
        ),
      ),
    );
    await show([]);
    expect(find.text('View boundary'), findsNothing);
    await show(_points);
    expect(find.text('4 points marked'), findsOneWidget);
    await tester.tap(find.text('View boundary'));
    await tester.pumpAndSettle();
    expect(find.byType(PolygonLayer), findsOneWidget);
  });
}
