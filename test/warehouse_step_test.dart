import 'package:copramis_tool/app/features/certification_offline_v2/models/warehouse_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/warehouse_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

WarehouseDraft warehouse(String name) => WarehouseDraft(
  warehouseName: name,
  physicalAddress: 'Main road',
  wardId: 'ward-1',
  locationSnapshot: 'Village One',
  latitude: -6.8,
  longitude: 39.2,
  capacityMt: 25,
  ownershipType: 'PRIVATE',
  warehouseDomainActivityId: 'activity-1',
  registeredWithOtherAuthority: true,
  regionId: 'region-1',
  districtId: 'district-1',
);

void main() {
  Finder field() => find.descendant(
    of: find.byType(WarehouseStep).last,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is CustomTextField && widget.labelText == 'Warehouse name',
    ),
  );
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<_HarnessState> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: _Harness(key: key)),
      ),
    );
    await tester.pumpAndSettle();
    return key.currentState!;
  }

  testWidgets('adding another warehouse retains both existing rows', (
    tester,
  ) async {
    final state = await open(tester);
    await tap(tester, find.text('Add another warehouse'));
    expect(state.warehouses, hasLength(3));
    expect(state.warehouses.map((item) => item.warehouseName), [
      'First store',
      'Second store',
      'Third store',
    ]);
    expect(state.warehouses.last.toPayload()['changeAction'], 'ADD');
    expect(find.text('Added warehouses (3)'), findsOneWidget);
    expect(tester.widget<CustomTextField>(field()).controller!.text, isEmpty);
  });

  testWidgets(
    'editing replaces only selected row and preserves location data',
    (tester) async {
      final state = await open(tester);
      final first = state.warehouses.first;
      final second = state.warehouses.last;
      await tap(tester, find.byTooltip('Edit warehouse').last);
      expect(
        tester.widget<CustomTextField>(field()).controller!.text,
        'Second store',
      );
      await tester.enterText(
        find.descendant(of: field(), matching: find.byType(TextField)),
        'Updated store',
      );
      await tap(tester, find.text('Save changes'));
      expect(state.warehouses, hasLength(2));
      expect(identical(state.warehouses.first, first), isTrue);
      expect(state.warehouses.last.toPayload(), {
        ...second.toPayload(),
        'warehouseName': 'Updated store',
      });
      expect(
        tester.widget<CustomTextField>(field()).controller!.text,
        'Third store',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('warehouse editing works on a phone screen', (tester) async {
    final state = await open(tester);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Edit warehouse').first);
    await tap(tester, find.text('Save changes'));
    expect(state.warehouses, hasLength(2));
    expect(find.text('Edit warehouse'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancel and invalid edits leave saved warehouses unchanged', (
    tester,
  ) async {
    final state = await open(tester);
    final original = state.warehouses.first;
    await tap(tester, find.byTooltip('Edit warehouse').first);
    await tester.enterText(
      find.descendant(of: field(), matching: find.byType(TextField)),
      '',
    );
    await tap(tester, find.text('Save changes'));
    expect(find.text('Edit warehouse'), findsOneWidget);
    expect(identical(state.warehouses.first, original), isTrue);
    await tap(tester, find.text('Cancel'));
    expect(
      tester.widget<CustomTextField>(field()).controller!.text,
      'Third store',
    );
    await tap(tester, find.byTooltip('Remove warehouse 1'));
    expect(state.warehouses, hasLength(1));
    expect(state.warehouses.single.warehouseName, 'Second store');
  });
}

class _Harness extends StatefulWidget {
  const _Harness({super.key});
  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  List<WarehouseDraft> warehouses = [
    warehouse('First store'),
    warehouse('Second store'),
  ];
  @override
  Widget build(BuildContext context) => WarehouseStep(
    warehouses: warehouses,
    onChanged: (value) => setState(() => warehouses = value),
    wards: const [RegistrationReferenceOption(id: 'ward-1', label: 'Ward One')],
    villages: const [
      RegistrationReferenceOption(
        id: 'village-1',
        label: 'Village One',
        wardId: 'ward-1',
      ),
    ],
    activities: const [
      RegistrationReferenceOption(
        id: 'activity-1',
        label: 'Storage',
        data: {'domainId': 'domain-1', 'domainName': 'Grains'},
      ),
    ],
    initialDraft: const {
      'name': 'Third store',
      'address': 'Another road',
      'capacity': '30',
      'wardId': 'ward-1',
      'villageId': 'village-1',
      'ownershipType': 'PRIVATE',
      'domainId': 'domain-1',
      'activityId': 'activity-1',
      'latitude': -6.8,
      'longitude': 39.2,
    },
  );
}
