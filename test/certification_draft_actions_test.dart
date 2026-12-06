import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cases = {
    'DRAFT': 'Continue editing',
    'READY_TO_SYNC': 'Upload',
    'RETRY': 'Retry upload',
    'AWAITING_CONFIRMATION': 'Retry confirmation',
    'PENDING': 'Check status',
    'CLASSIFIED': 'Check status',
    'FAILED': 'Check status',
    'UPLOAD_BLOCKED': 'Retry upload',
    'REJECTED': 'Edit and retry',
    'NEEDS_CORRECTION': 'Edit and retry',
    'APPLIED': null,
    'NEEDS_REVIEW': null,
  };
  for (final entry in cases.entries) {
    testWidgets('${entry.key} offers the appropriate three-dot action', (
      tester,
    ) async {
      var viewed = 0;
      var edited = 0;
      var synced = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CertificationDraftCard(
              draft: {
                'client_item_id': 'one',
                'status': entry.key,
                'payload': {
                  'party': {'legalName': 'Test producer'},
                },
              },
              onView: () => viewed++,
              onEdit: () => edited++,
              onSyncAction: () => synced++,
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text('View details'), findsOneWidget);
      if (entry.value == null) {
        for (final label in [
          'Upload',
          'Retry upload',
          'Retry confirmation',
          'Check status',
          'Edit and retry',
          'Continue editing',
          'Edit',
        ]) {
          expect(find.text(label), findsNothing);
        }
        expect(find.text('Synced'), findsOneWidget);
        await tester.tap(find.text('View details'));
        expect(viewed, 1);
      } else {
        expect(find.text(entry.value!), findsOneWidget);
        if (entry.key == 'UPLOAD_BLOCKED') {
          expect(find.text('View issue'), findsOneWidget);
        }
        await tester.tap(find.text(entry.value!));
        if (['DRAFT', 'REJECTED', 'NEEDS_CORRECTION'].contains(entry.key)) {
          expect(edited, 1);
          expect(synced, 0);
        } else {
          expect(synced, 1);
          expect(edited, 0);
        }
      }
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a running action replaces the menu with a progress indicator', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CertificationDraftCard(
            draft: {'status': 'PENDING'},
            onView: () {},
            onEdit: () {},
            onSyncAction: () {},
            isSyncing: true,
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });
}
