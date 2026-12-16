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
    testWidgets(
      '${entry.key} offers the appropriate action when the card is tapped',
      (tester) async {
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
        await tester.tap(find.text('Test producer'));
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
      },
    );
  }

  testWidgets('three dots still open the same card menu', (tester) async {
    var viewed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CertificationDraftCard(
            draft: {
              'status': 'APPLIED',
              'payload': {
                'party': {'legalName': 'Test producer'},
              },
            },
            onView: () => viewed++,
            onEdit: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('View details'), findsOneWidget);
    await tester.tap(find.text('View details'));
    await tester.pumpAndSettle();
    expect(viewed, 1);
  });

  testWidgets(
    'whole card and dots open the popup at the same left-hand anchor',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                CertificationDraftCard(
                  draft: {
                    'status': 'READY_TO_SYNC',
                    'payload': {
                      'party': {'legalName': 'Test producer'},
                    },
                  },
                  onView: () {},
                  onEdit: () {},
                  onSyncAction: () {},
                ),
              ],
            ),
          ),
        ),
      );
      final dots = tester.getRect(find.byIcon(Icons.more_vert));
      final card = tester.getRect(find.byType(CertificationDraftCard));
      await tester.tapAt(Offset(card.left + 8, card.center.dy));
      await tester.pumpAndSettle();
      final fromCard = tester.getRect(find.text('View details'));
      expect(fromCard.right, lessThan(dots.right));
      await tester.tapAt(const Offset(5, 590));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('View details')), fromCard);
    },
  );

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
