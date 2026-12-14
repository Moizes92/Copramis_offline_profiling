import 'dart:async';

import 'package:copramis_tool/app/features/grower_registration/views/widgets/farm_boundary_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

class _Gps extends GeolocatorPlatform {
  final updates = StreamController<Position>.broadcast();
  Completer<Position>? pending;
  int requests = 0;

  Position position(double latitude, double longitude) => Position(
    latitude: latitude,
    longitude: longitude,
    timestamp: DateTime(2026, 12, 14),
    accuracy: 100,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    requests++;
    return pending == null ? position(-6, 35) : await pending!.future;
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      updates.stream;
}

void main() {
  const warning = 'These coordinates have already been captured.';

  Future<_Gps> mount(
    WidgetTester tester, {
    List<BoundaryPoint> existing = const [],
    ValueChanged<List<BoundaryPoint>>? onSaved,
  }) async {
    final previous = GeolocatorPlatform.instance;
    final gps = _Gps();
    GeolocatorPlatform.instance = gps;
    addTearDown(() async {
      GeolocatorPlatform.instance = previous;
      await gps.updates.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BoundaryMapCaptureSheet(
            existingPoints: existing,
            showHeader: false,
            closeOnSave: false,
            onSaved: onSaved,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    gps.updates.add(gps.position(-6, 35));
    await tester.pumpAndSettle();
    return gps;
  }

  Future<void> capture(WidgetTester tester) async {
    await tester.tap(find.text('Add Point'));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  testWidgets('rapid and stationary taps cannot add duplicate corners', (
    tester,
  ) async {
    await mount(tester);
    final tap = tester
        .widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Add Point'),
        )
        .onPressed!;
    tap();
    tap();
    tap();
    await tester.pumpAndSettle();
    await capture(tester);
    expect(find.text('1 point'), findsOneWidget);
    expect(find.text(warning), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Done'))
          .onPressed,
      isNull,
    );
    await close(tester);
  });

  testWidgets('checks all corners and allows recapture after undo', (
    tester,
  ) async {
    final gps = await mount(tester);
    await capture(tester);
    // Even a tiny latitude change is a distinct coordinate pair.
    gps.updates.add(gps.position(-5.99999999, 35));
    await tester.pumpAndSettle();
    await capture(tester);
    expect(find.text('2 points'), findsOneWidget);
    expect(find.text(warning), findsNothing);
    // A longitude-only change is also allowed.
    gps.updates.add(gps.position(-6, 35.00000001));
    await tester.pumpAndSettle();
    await capture(tester);
    expect(find.text('3 points'), findsOneWidget);
    expect(find.text(warning), findsNothing);
    gps.updates.add(gps.position(-6, 35));
    await tester.pumpAndSettle();
    await capture(tester);
    expect(find.text('3 points'), findsOneWidget);
    expect(find.text(warning), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text(warning), findsNothing);
    gps.updates.add(gps.position(-6, 35.00000001));
    await tester.pumpAndSettle();
    await capture(tester);
    expect(find.text('3 points'), findsOneWidget);
    await close(tester);
  });

  testWidgets('checks existing corners and saves three distinct corners', (
    tester,
  ) async {
    List<BoundaryPoint>? saved;
    final gps = await mount(
      tester,
      existing: const [BoundaryPoint(latitude: -6, longitude: 35)],
      onSaved: (points) => saved = List.of(points),
    );
    await capture(tester);
    expect(find.text('1 point'), findsOneWidget);
    for (final longitude in [35.0001, 35.0002]) {
      gps.updates.add(
        gps.position(longitude == 35.0001 ? -6 : -5.9999, longitude),
      );
      await tester.pumpAndSettle();
      await capture(tester);
    }
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(saved, hasLength(3));
    expect(
      saved!.map((p) => '${p.latitude},${p.longitude}').toSet(),
      hasLength(3),
    );
    await close(tester);
  });

  testWidgets('only one request runs and capture unlocks after completion', (
    tester,
  ) async {
    final gps = await mount(tester);
    // Default centre and low accuracy force the explicit GPS request path.
    gps.updates.add(gps.position(-6.369028, 34.888822));
    await tester.pumpAndSettle();
    final pending = Completer<Position>();
    gps.pending = pending;
    final before = gps.requests;
    final tap = tester
        .widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Add Point'),
        )
        .onPressed!;
    tap();
    tap();
    await tester.pump();
    expect(gps.requests, before + 1);
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Capturing...'),
          )
          .onPressed,
      isNull,
    );
    pending.complete(gps.position(-6, 35));
    await tester.pumpAndSettle();
    expect(find.text('1 point'), findsOneWidget);
    expect(find.text('Add Point'), findsOneWidget);
    await close(tester);
  });
}
