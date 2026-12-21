import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/pages/certification_registration_setup_page.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/registration_issues_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('individual names are saved together and restored separately', (
    tester,
  ) async {
    final repository = _DraftRepository();
    await _openWizard(tester, OfflineRegistrationType.producer, repository);
    await _tap(tester, 'Continue');
    for (final entry in {
      'First name': ' Lucas ',
      'Middle name': ' John ',
      'Last name': ' Macha ',
    }.entries) {
      await tester.ensureVisible(_input(entry.key));
      await tester.enterText(_input(entry.key), entry.value);
    }
    await _tap(tester, 'Save as draft');
    final payload = repository.saved!['payload'] as Map<String, dynamic>;
    final party = payload['party'] as Map<String, dynamic>;
    expect(party['legalName'], 'Lucas John Macha');
    expect(party['tradingName'], 'Lucas John Macha');

    await _launch(tester);
    for (final entry in {
      'First name': ' Lucas ',
      'Middle name': ' John ',
      'Last name': ' Macha ',
    }.entries) {
      expect(
        tester.widget<TextField>(_input(entry.key)).controller?.text,
        entry.value,
      );
    }
  });

  for (final type in OfflineRegistrationType.values) {
    final producer = type == OfflineRegistrationType.producer;
    testWidgets('${type.name} drafts resume with unfinished site entries', (
      tester,
    ) async {
      final repository = _DraftRepository();
      await _openWizard(tester, type, repository);
      await _tap(tester, 'Continue');
      await _tap(tester, 'Continue');
      final siteName = producer ? 'Farm name (optional)' : 'Warehouse name';
      await tester.enterText(_input(siteName), 'Unfinished site');
      await _tap(tester, 'Save as draft');

      expect(repository.saved?['status'], 'DRAFT');
      expect(repository.saved?['client_item_id'], 'draft-1');

      await _launch(tester);
      final field = tester.widget<TextField>(_input(siteName));
      expect(field.controller?.text, 'Unfinished site');
      await _tap(tester, 'Continue');
      expect(find.text('Submit Application'), findsOneWidget);
      await _tap(tester, 'Save as draft');
      expect(repository.updatedId, 'draft-1');
    });

    testWidgets('${type.name} reports issues across skipped steps on submit', (
      tester,
    ) async {
      final repository = _DraftRepository();
      await _openWizard(tester, type, repository);
      for (var step = 0; step < 3; step++) {
        await _tap(tester, 'Continue');
        expect(find.text('Phone number is required.'), findsNothing);
      }
      await _tap(tester, 'Submit Application');

      final siteIssue = producer
          ? 'Add at least one farm.'
          : 'Add at least one warehouse.';
      expect(repository.saved, isNull);
      await _scrollIssueIntoView(tester, siteIssue);
      expect(find.text(siteIssue), findsOneWidget);
      await _scrollIssueIntoView(tester, 'Attach Operation permit.');
      expect(find.text('Attach Operation permit.'), findsWidgets);
      await tester.drag(find.byType(ListView).last, const Offset(0, 1000));
      await tester.pumpAndSettle();
      await _tap(tester, 'Phone number is required.');
      expect(_input('Phone number').hitTestable(), findsOneWidget);
      expect(find.text('Phone number is required.'), findsOneWidget);

      await tester.enterText(_input('Phone number'), '0712345678');
      await tester.pumpAndSettle();
      expect(find.text('Phone number is required.'), findsNothing);
      await _tap(tester, producer ? 'Details' : 'Review');
      expect(find.text('Phone number is required.'), findsNothing);
      await tester.tap(find.textContaining(' to submit').first);
      await tester.pumpAndSettle();
      await _scrollIssueIntoView(tester, siteIssue);
      await _tap(tester, siteIssue);
      expect(
        find.text(producer ? 'Add farm' : 'Add warehouse').hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'a failed save keeps the same step and input available for retry',
    (tester) async {
      final repository = _DraftRepository()..failNextSave = true;
      await _openWizard(tester, OfflineRegistrationType.producer, repository);
      await tester.enterText(_input('Phone number'), '07123');
      await _tap(tester, 'Save as draft');
      expect(
        find.text('Could not save the draft. Try saving again.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(_input('Phone number')).controller?.text,
        '07123',
      );
      await _tap(tester, 'Save as draft');
      await _launch(tester);
      expect(
        tester.widget<TextField>(_input('Phone number')).controller?.text,
        '07123',
      );
    },
  );

  testWidgets('a legacy farm error opens the specific farm for correction', (
    tester,
  ) async {
    final repository = _DraftRepository()
      ..saved = {
        'client_item_id': 'draft-1',
        'payload': {
          'producer': {
            'farms': [
              for (var index = 1; index <= 2; index++)
                {
                  'farmName': 'Plot $index',
                  'areaValue': index,
                  'location': {'wardId': 'ward-1'},
                  'crops': [
                    {'cropId': 'crop-1'},
                  ],
                  if (index == 1) 'farmingPractice': 'CROP_ROTATION',
                },
            ],
          },
        },
      };
    await _openWizard(tester, OfflineRegistrationType.producer, repository);
    await _tap(tester, 'Details');
    await _tap(tester, 'Submit Application');
    await _scrollIssueIntoView(tester, 'Select a farming practice for Farm 2.');
    await _tap(tester, 'Select a farming practice for Farm 2.');
    final dropdown = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownMenu<String> &&
          widget.hintText == 'Select farming practice',
    );
    expect(dropdown.hitTestable(), findsOneWidget);
    await tester.tap(
      find.descendant(of: dropdown, matching: find.byType(IconButton)),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'Crop rotation');
    expect(find.text('Select a farming practice for Farm 2.'), findsNothing);
  });

  testWidgets('switching profile type updates the required fields', (
    tester,
  ) async {
    final repository = _DraftRepository()
      ..saved = {
        'client_item_id': 'draft-1',
        'payload': {
          'party': {'partyType': 'COMPANY'},
        },
      };
    await _openWizard(
      tester,
      OfflineRegistrationType.warehouseOwner,
      repository,
    );
    await _tap(tester, 'Review');
    await _tap(tester, 'Submit Application');
    await _scrollIssueIntoView(tester, 'BRELA number is required.');
    expect(find.text('BRELA number is required.'), findsOneWidget);
    await tester.drag(find.descendant(of: find.byType(RegistrationIssuesSheet), matching: find.byType(ListView)), const Offset(0, 800));
    await tester.pumpAndSettle();
    await _scrollIssueIntoView(tester, 'Legal business name is required');
    expect(find.text('Legal business name is required'), findsWidgets);
    await _tap(tester, 'Legal business name is required');
    final profileMenu = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownMenu<String> &&
          widget.hintText == 'Select business profile type',
    );
    await tester.tap(
      find.descendant(of: profileMenu, matching: find.byType(IconButton)),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'Individual');
    await _tap(tester, 'Review');
    expect(find.text('Legal business name is required'), findsNothing);
    await _tap(tester, 'Submit Application');
    await _scrollIssueIntoView(tester, 'TIN number is required');
    expect(find.text('TIN number is required'), findsWidgets);
  });

  testWidgets('only a complete application is queued, with no draft metadata', (
    tester,
  ) async {
    final repository = _DraftRepository()
      ..saved = {
        'client_item_id': 'draft-1',
        'status': 'DRAFT',
        'payload': {
          'accountStatus': 'EXISTS',
          'account': {'username': 'owner@example.org'},
          'partyIdentifiers': {'tinNumber': '123456789'},
          'partyExists': true,
          'attributes': [
            {
              'fieldCode': 'PERMIT',
              'documentBase64': 'dGVzdA==',
              'documentName': 'permit.pdf',
              'documentMimeType': 'application/pdf',
              'documentSizeBytes': 4,
            },
          ],
          'warehouse': {
            'rows': [
              for (var index = 1; index <= 2; index++)
                {
                  'warehouseName': 'Central store $index',
                  'physicalAddress': 'Main road',
                  'wardId': 'ward-1',
                  'locationSnapshot': 'Village',
                  'latitude': -6.8,
                  'longitude': 39.2,
                  'capacityMt': 10,
                  'ownershipType': 'PRIVATE',
                  'warehouseDomainActivityId': 'activity-1',
                },
            ],
          },
        },
      };
    await _openWizard(
      tester,
      OfflineRegistrationType.warehouseOwner,
      repository,
    );
    expect(find.text('Account details'), findsOneWidget);
    await _tap(tester, 'Review');
    await tester.tap(find.text('Submit Application'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.saved?['status'], 'READY_TO_SYNC');
    expect(repository.updatedId, 'draft-1');
    expect(repository.saved?['payload'], isNot(contains('_localDraft')));
    final payload = repository.saved!['payload'] as Map<String, dynamic>;
    expect((payload['warehouse']['rows'] as List), hasLength(2));
    expect(payload['attributes'].single['documentBase64'], 'dGVzdA==');
  });
}

Future<void> _openWizard(
  WidgetTester tester,
  OfflineRegistrationType type,
  _DraftRepository repository, {
  Map<String, dynamic> references = const {
    'field-specs': [
      {
        'fieldCode': 'PERMIT',
        'label': 'Operation permit',
        'fieldKind': 'DOCUMENT',
        'isRequired': true,
      },
    ],
    'warehouse-activities': [
      {
        'domainId': 'domain-1',
        'domainName': 'Warehouse',
        'activities': [
          {'id': 'activity-1', 'name': 'Storage'},
        ],
      },
    ],
  },
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => CertificationRegistrationSetupPage(
                    operation: OfflineOperation(
                      id: 'operation-1',
                      code: 'TEST',
                      name: 'Test operation',
                      registrationType: type,
                      operationType: OfflineOperationType.agent,
                      wardIds: const [],
                      wardNames: const [],
                      status: 'ACTIVE',
                    ),
                    references: references,
                    repository: repository,
                    draft: repository.saved,
                  ),
                ),
              ),
              child: const Text('Open registration'),
            ),
          ),
        ),
      ),
    ),
  );
  await _launch(tester);
}

Future<void> _launch(WidgetTester tester) => _tap(tester, 'Open registration');

Future<void> _scrollIssueIntoView(WidgetTester tester, String text) async {
  final sheet = find.byType(RegistrationIssuesSheet);
  await tester.scrollUntilVisible(
    find.descendant(of: sheet, matching: find.text(text)),
    180,
    scrollable: find
        .descendant(of: sheet, matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder _input(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

class _DraftRepository extends CertificationV2LocalRepository {
  Map<String, dynamic>? saved;
  String? updatedId;
  bool failNextSave = false;

  @override
  Future<String> saveDraft({
    required String operationId,
    required String registrationType,
    required Map<String, dynamic> payload,
    String? clientItemId,
    String status = 'DRAFT',
  }) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('Simulated local write failure');
    }
    updatedId = clientItemId;
    saved = {
      'client_item_id': clientItemId ?? 'draft-1',
      'status': status,
      'payload': payload,
    };
    return saved!['client_item_id'] as String;
  }
}
