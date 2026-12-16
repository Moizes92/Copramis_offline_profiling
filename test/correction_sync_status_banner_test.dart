import 'dart:async';

import 'package:copramis_tool/app/core/services/auth/session_expiration_service.dart';
import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/features/auth/providers/auth_provider.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_correction_sync_state.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/correction_sync_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final workspace = 'f' * 64;
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    resetCorrectionSyncStatus();
    SessionExpirationService.instance.reset();
    await DatabaseService().activateWorkspace(workspace);
  });
  tearDown(() async {
    resetCorrectionSyncStatus();
    SessionExpirationService.instance.reset();
    await DatabaseService().deactivateWorkspace();
  });

  Future<void> show(
    WidgetTester tester, {
    VoidCallback? onSavedWork,
    Future<void> Function()? retry,
    bool authenticated = true,
  }) => tester.pumpWidget(
    ProviderScope(
      overrides: [authProvider.overrideWith(() => _Auth(authenticated))],
      child: MaterialApp(
        home: Scaffold(
          body: CorrectionSyncStatusBanner(
            onRetry: retry,
            child: Center(
              child: TextButton(
                onPressed: onSavedWork ?? () {},
                child: const Text('Open saved application'),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets(
    'loading is visible after login while saved work stays accessible',
    (tester) async {
      correctionSyncStatus.value = CorrectionSyncStatus(
        phase: CorrectionSyncPhase.loading,
        workspaceId: workspace,
      );
      var opened = false;
      await show(tester, onSavedWork: () => opened = true);
      expect(find.text('Checking for returned applications…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Open saved application'));
      expect(opened, isTrue);
      resetCorrectionSyncStatus();
      await tester.pump();
      expect(find.text('Checking for returned applications…'), findsNothing);
    },
  );

  testWidgets(
    'timeout offers one manual retry, spinner and success dismissal',
    (tester) async {
      correctionSyncStatus.value = CorrectionSyncStatus(
        phase: CorrectionSyncPhase.failed,
        workspaceId: workspace,
        message: 'The server took too long to respond. Saved offline data is still available.',
      );
      final gate = Completer<void>();
      var requests = 0;
      await show(
        tester,
        retry: () async {
          requests++;
          correctionSyncStatus.value = CorrectionSyncStatus(
            phase: CorrectionSyncPhase.loading,
            workspaceId: workspace,
          );
          await gate.future;
          resetCorrectionSyncStatus();
        },
      );
      expect(find.text('Couldn’t check returned applications'), findsOneWidget);
      expect(find.textContaining('server took too long'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(requests, 1);
      expect(find.text('Retry'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
      expect(requests, 1);
      gate.complete();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );

  testWidgets('operation sheet covers the dashboard correction loader', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    correctionSyncStatus.value = CorrectionSyncStatus(
      phase: CorrectionSyncPhase.loading,
      workspaceId: workspace,
    );
    await show(
      tester,
      onSavedWork: () {
        showModalBottomSheet<void>(
          context: tester.element(find.byType(CorrectionSyncStatusBanner)),
          builder: (_) => const SizedBox(
            key: ValueKey('operation-sheet'),
            height: 220,
            width: double.infinity,
            child: Center(child: Text('Select operation')),
          ),
        );
      },
    );
    await tester.tap(find.text('Open saved application'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final spinner = tester.getCenter(find.byType(CircularProgressIndicator));
    final sheet = tester.getRect(find.byKey(const ValueKey('operation-sheet')));
    expect(sheet.contains(spinner), isTrue, reason: 'sheet=$sheet spinner=$spinner');
    // The same coordinates hit the sheet, not the loader behind its route.
    await tester.tapAt(spinner);
    await tester.pump();
    expect(find.text('Select operation'), findsOneWidget);
    Navigator.of(tester.element(find.text('Select operation'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('error can be dismissed without navigation', (tester) async {
    correctionSyncStatus.value = CorrectionSyncStatus(
      phase: CorrectionSyncPhase.failed,
      workspaceId: workspace,
    );
    await show(tester);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(find.text('Couldn’t check returned applications'), findsNothing);
    expect(find.text('Open saved application'), findsOneWidget);
  });

  testWidgets('status from another account is hidden', (tester) async {
    correctionSyncStatus.value = CorrectionSyncStatus(
      phase: CorrectionSyncPhase.failed,
      workspaceId: 'a' * 64,
    );
    await show(tester);
    expect(find.text('Couldn’t check returned applications'), findsNothing);
  });

  testWidgets('status is hidden on login screen and on session expiration', (
    tester,
  ) async {
    correctionSyncStatus.value = CorrectionSyncStatus(
      phase: CorrectionSyncPhase.loading,
      workspaceId: workspace,
    );
    await show(tester, authenticated: false);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await show(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    SessionExpirationService.instance.expire();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}

class _Auth extends AuthNotifier {
  _Auth(this.authenticated);
  final bool authenticated;
  @override
  AuthState build() => authenticated
      ? AuthAuthenticated(accessToken: 'test')
      : AuthUnauthenticated();
}
