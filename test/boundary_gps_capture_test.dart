import 'dart:async';
import 'dart:convert';

import 'package:copramis_tool/app/features/grower_registration/views/widgets/farm_boundary_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

class _Gps extends GeolocatorPlatform {
  final updates = StreamController<Position>.broadcast();
  int requests = 0;
  int lastKnownRequests = 0;
  bool initialRequestsTimeout = false;

  Position position(
    double lat,
    double lng, {
    DateTime? timestamp,
    double accuracy = 8,
  }) => Position(
    latitude: lat,
    longitude: lng,
    timestamp: timestamp ?? DateTime.now(),
    accuracy: accuracy,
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
    if (initialRequestsTimeout) throw TimeoutException('No initial fix');
    return position(
      -6,
      35,
      timestamp: DateTime.now().subtract(const Duration(minutes: 3)),
    );
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async {
    lastKnownRequests++;
    return position(
      -6,
      35,
      timestamp: DateTime.now().subtract(const Duration(minutes: 3)),
    );
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      updates.stream;
}

void main() {
  const waiting = 'Waiting for GPS signal, move to an open area';
  const duplicate = 'These coordinates have already been captured.';
  late _Gps gps;
  late GeolocatorPlatform previous;
  late DebugPrintCallback previousPrint;
  late List<Map<String, dynamic>> logs;

  setUp(() {
    previous = GeolocatorPlatform.instance;
    gps = _Gps();
    GeolocatorPlatform.instance = gps;
    logs = [];
    previousPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null && message.startsWith('[FarmGPS] ')) {
        logs.add(
          jsonDecode(message.substring('[FarmGPS] '.length))
              as Map<String, dynamic>,
        );
      } else {
        previousPrint(message, wrapWidth: wrapWidth);
      }
    };
  });
  tearDown(() async {
    GeolocatorPlatform.instance = previous;
    debugPrint = previousPrint;
    await gps.updates.close();
    expect(gps.lastKnownRequests, 0);
  });

  Future<void> mount(
    WidgetTester tester, {
    List<BoundaryPoint> existing = const [],
    ValueChanged<List<BoundaryPoint>>? onSaved,
  }) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      debugPrint = previousPrint;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BoundaryMapCaptureSheet(
            existingPoints: existing,
            onSaved: onSaved,
            showHeader: false,
            closeOnSave: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.text('Add Point'));
    await tester.pump();
  }

  Future<void> emit(WidgetTester tester, Position point) async {
    gps.updates.add(point);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> capture(WidgetTester tester, double lat, double lng) async {
    await start(tester);
    await emit(tester, gps.position(lat, lng));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  testWidgets('initial timeouts and an old map never become the first corner', (
    tester,
  ) async {
    gps.initialRequestsTimeout = true;
    await mount(tester);
    expect(gps.requests, 2);
    await start(tester);
    await tester.pump(const Duration(seconds: 40));
    expect(find.text('0 points'), findsOneWidget);
    expect(find.text('Capturing...'), findsOneWidget);
    await emit(
      tester,
      gps.position(
        -6,
        35,
        timestamp: DateTime.now().subtract(const Duration(minutes: 3)),
      ),
    );
    expect(find.text('0 points'), findsOneWidget);
    await emit(tester, gps.position(-5.9998, 35));
    await tester.pumpAndSettle();
    expect(find.text('1 point'), findsOneWidget);
    expect(gps.requests, 2);
    expect(
      logs.singleWhere(
        (l) => l['event'] == 'capture_source_selected',
      )['source'],
      'next_stream_fix',
    );
    await close(tester);
  });

  testWidgets(
    'every tap requires another stream fix; exact duplicates stay rejected',
    (tester) async {
      await mount(tester);
      await capture(tester, -6, 35);
      await start(tester);
      expect(find.text('1 point'), findsOneWidget);
      expect(find.text(duplicate), findsNothing);
      await emit(tester, gps.position(-6, 35));
      await tester.pumpAndSettle();
      expect(find.text(duplicate), findsOneWidget);
      expect(find.text('1 point'), findsOneWidget);
      expect(
        logs.singleWhere(
          (l) => l['event'] == 'capture_duplicate_rejected',
        )['matchedCornerIndex'],
        1,
      );
      // Preserve exact comparison: even a tiny coordinate difference is allowed.
      await capture(tester, -5.99999999, 35);
      expect(find.text('2 points'), findsOneWidget);
      await close(tester);
    },
  );

  testWidgets('checks all existing corners and undo permits recapture', (
    tester,
  ) async {
    await mount(
      tester,
      existing: const [BoundaryPoint(latitude: -6, longitude: 35)],
    );
    await capture(tester, -5.9998, 35);
    await capture(tester, -6, 35);
    expect(find.text('2 points'), findsOneWidget);
    expect(find.text(duplicate), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    await capture(tester, -5.9998, 35);
    expect(find.text('2 points'), findsOneWidget);
    await close(tester);
  });

  testWidgets(
    'stale replay, future timestamps and poor accuracy keep waiting',
    (tester) async {
      await mount(tester);
      final cached = gps.position(
        -6,
        35,
        timestamp: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      await emit(tester, cached);
      await start(tester);
      await emit(tester, cached);
      await emit(
        tester,
        gps.position(
          -6,
          35,
          timestamp: DateTime.now().add(const Duration(minutes: 1)),
        ),
      );
      await emit(tester, gps.position(-6, 35, accuracy: 100));
      expect(find.text('0 points'), findsOneWidget);
      expect(find.text('Capturing...'), findsOneWidget);
      await emit(tester, gps.position(-6, 35));
      await tester.pumpAndSettle();
      expect(find.text('1 point'), findsOneWidget);
      expect(
        logs.where((l) => l['event'] == 'capture_fix_ignored'),
        hasLength(3),
      );
      await close(tester);
    },
  );

  testWidgets('queued taps yield one corner and timeout unlocks retry', (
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
    await tester.pump();
    await tester.pump(const Duration(seconds: 59));
    expect(find.text('Capturing...'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text(waiting), findsOneWidget);
    expect(find.text('0 points'), findsOneWidget);
    await capture(tester, -6, 35);
    expect(find.text('1 point'), findsOneWidget);
    expect(logs.where((l) => l['event'] == 'capture_ignored'), hasLength(2));
    await close(tester);
  });

  testWidgets(
    'rapid sequential corners save and controls lock while capturing',
    (tester) async {
      List<BoundaryPoint>? saved;
      await mount(tester, onSaved: (points) => saved = List.of(points));
      await capture(tester, -6, 35);
      await capture(tester, -5.9998, 35);
      await capture(tester, -6, 35.0002);
      await start(tester);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Done'))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Undo'))
            .onPressed,
        isNull,
      );
      await emit(tester, gps.position(-5.9998, 35.0002));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(saved, hasLength(4));
      expect(gps.requests, 2);
      await close(tester);
    },
  );

  testWidgets('stream errors resolve pending capture without cached fallback', (
    tester,
  ) async {
    await mount(tester);
    await start(tester);
    gps.updates.addError(StateError('GPS unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Add Point'), findsOneWidget);
    expect(find.text(waiting), findsOneWidget);
    expect(find.text('0 points'), findsOneWidget);
    await capture(tester, -6, 35);
    expect(find.text('1 point'), findsOneWidget);
    await close(tester);
  });

  testWidgets('closing a pending capture cancels the wait safely', (
    tester,
  ) async {
    await mount(tester);
    await start(tester);
    await close(tester);
    await tester.pump(const Duration(seconds: 61));
    expect(tester.takeException(), isNull);
  });
}
