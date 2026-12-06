import 'dart:convert';
import 'dart:io';

import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/producer_farm_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/farm_boundary_capture_field.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/farmer_photo_capture_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/multi_select_dropdown_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
import 'package:copramis_tool/app/features/grower_registration/views/widgets/farm_boundary_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=';
final _photo = FileUploadResult(
  file: File(''),
  fileName: 'farm.png',
  base64String: _png,
  mimeType: 'image/png',
  fileSize: 68,
);
final _survey = FileUploadResult(
  file: File(''),
  fileName: 'survey.pdf',
  base64String: 'JVBERi0xLjQ=',
  mimeType: 'application/pdf',
  fileSize: 8,
);
ProducerFarmDraft _farm(
  String name, {
  String ward = 'ward-1',
  String village = 'village-1',
  String tenure = 'OTHER',
  String practice = 'INTERCROPPING',
  List<String> crops = const ['crop-1', 'crop-2'],
  bool attachments = true,
  String areaUnit = 'ACRES',
}) => ProducerFarmDraft(
  name: name,
  wardId: ward,
  villageId: village,
  areaValue: 12.5,
  areaUnit: areaUnit,
  cultivatedAreaValue: 8.25,
  landTenureCode: tenure,
  landTenureOther: tenure == 'OTHER' ? 'Family agreement' : null,
  farmingPractice: practice,
  cropIds: crops,
  locationIds: const {
    'regionId': 'region-1',
    'districtId': 'district-1',
    'councilId': 'council-1',
  },
  boundaryPoints: const [
    {'latitude': -6.1, 'longitude': 35.1},
    {'latitude': -6.2, 'longitude': 35.2},
    {'latitude': -6.3, 'longitude': 35.1},
  ],
  boundaryCaptureMethod: attachments ? 'MANUAL_ENTRY' : 'GPS_TRACE',
  surveyDocument: attachments ? _survey : null,
  farmPhoto: attachments ? _photo : null,
);

void main() {
  Finder editor() => find.byType(ProducerFarmStep).last;
  Finder field(String label) => find.descendant(
    of: editor(),
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomTextField && widget.labelText == label,
    ),
  );
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    for (
      var attempt = 0;
      target.hitTestable().evaluate().isEmpty && attempt < 12;
      attempt++
    ) {
      await tester.drag(
        find
            .descendant(of: editor(), matching: find.byType(CustomScrollView))
            .first,
        const Offset(0, -350),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<_HarnessState> open(
    WidgetTester tester,
    List<ProducerFarmDraft> farms,
  ) async {
    tester.view.physicalSize = const Size(1000, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _Harness(key: key, initial: farms),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return key.currentState!;
  }

  Future<void> edit(WidgetTester tester, int index) =>
      tap(tester, find.byTooltip('Edit farm').at(index));

  testWidgets(
    'Edit restores every locally stored farm field and image preview',
    (tester) async {
      final original = _farm('First farm');
      await open(tester, [original]);
      await edit(tester, 0);
      for (final entry in {
        'Farm name (optional)': 'First farm',
        'Farm area (acres)': '12.5',
        'Cultivated area (optional)': '8.25',
        'Describe land ownership': 'Family agreement',
      }.entries) {
        expect(
          tester.widget<CustomTextField>(field(entry.key)).controller!.text,
          entry.value,
        );
      }
      final dropdowns = tester.widgetList<StandardDropdownMenu>(
        find.descendant(
          of: editor(),
          matching: find.byType(StandardDropdownMenu),
        ),
      );
      for (final entry in {
        'Farm location ward': 'ward-1',
        'Village': 'village-1',
        'Land ownership': 'OTHER',
        'Farming practice': 'INTERCROPPING',
      }.entries) {
        expect(
          dropdowns
              .singleWhere((widget) => widget.label == entry.key)
              .initialSelection,
          entry.value,
        );
      }
      expect(
        tester
            .widget<MultiSelectDropdownField>(
              find.descendant(
                of: editor(),
                matching: find.byType(MultiSelectDropdownField),
              ),
            )
            .selectedValues,
        ['crop-1', 'crop-2'],
      );
      final boundary = tester
          .widget<FarmBoundaryCaptureField>(
            find.descendant(
              of: editor(),
              matching: find.byType(FarmBoundaryCaptureField),
            ),
          )
          .value;
      expect(boundary.points.map((point) => point.latitude), [
        -6.1,
        -6.2,
        -6.3,
      ]);
      expect(boundary.method, 'MANUAL_ENTRY');
      expect(boundary.surveyDocument!.toJson(), _survey.toJson());
      final photo = tester.widget<FarmerPhotoCaptureField>(
        find.descendant(
          of: editor(),
          matching: find.byType(FarmerPhotoCaptureField),
        ),
      );
      expect(photo.initialFile!.toJson(), _photo.toJson());
      final preview = tester.widget<Image>(
        find.descendant(of: editor(), matching: find.byType(Image)),
      );
      expect((preview.image as MemoryImage).bytes, base64Decode(_png));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Save replaces only the selected farm and preserves hidden data',
    (tester) async {
      final first = _farm('First farm');
      final second = _farm('Second farm');
      final harness = await open(tester, [first, second]);
      await edit(tester, 1);
      await tester.enterText(
        find.descendant(
          of: field('Farm name (optional)'),
          matching: find.byType(TextField),
        ),
        'Corrected farm',
      );
      await tap(tester, find.text('Save changes'));
      expect(find.text('Edit farm'), findsNothing);
      expect(harness.farms, hasLength(2));
      expect(identical(harness.farms.first, first), isTrue);
      final expected = {...second.toPayload(), 'farmName': 'Corrected farm'};
      expect(harness.farms.last.toPayload(), expected);
    },
  );

  testWidgets(
    'changed dropdowns, photo and boundary save to the selected farm',
    (tester) async {
      final harness = await open(tester, [_farm('First farm')]);
      await edit(tester, 0);
      Future<void> select(String label, String value) async {
        final dropdown = tester
            .widgetList<StandardDropdownMenu>(
              find.descendant(
                of: editor(),
                matching: find.byType(StandardDropdownMenu),
              ),
            )
            .singleWhere((widget) => widget.label == label);
        dropdown.onSelected(value);
        await tester.pumpAndSettle();
      }

      await select('Farm location ward', 'ward-2');
      await select('Village', 'village-2');
      await select('Land ownership', 'LEASE');
      await select('Farming practice', 'MIXED_FARMING');
      tester
          .widget<MultiSelectDropdownField>(
            find.descendant(
              of: editor(),
              matching: find.byType(MultiSelectDropdownField),
            ),
          )
          .onChanged(['crop-2']);
      final replacement = FileUploadResult(
        file: File(''),
        fileName: 'replacement.png',
        base64String: _png,
        mimeType: 'image/png',
        fileSize: 68,
      );
      tester
          .widget<FarmerPhotoCaptureField>(
            find.descendant(
              of: editor(),
              matching: find.byType(FarmerPhotoCaptureField),
            ),
          )
          .onFileChanged(replacement);
      tester
          .widget<FarmBoundaryCaptureField>(
            find.descendant(
              of: editor(),
              matching: find.byType(FarmBoundaryCaptureField),
            ),
          )
          .onChanged(
            FarmBoundaryCaptureValue(
              points: [
                BoundaryPoint(latitude: -7.1, longitude: 36.1),
                BoundaryPoint(latitude: -7.2, longitude: 36.2),
                BoundaryPoint(latitude: -7.3, longitude: 36.1),
              ],
              method: 'GPS_TRACE',
            ),
          );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save changes'));
      final updated = harness.farms.single;
      expect(updated.wardId, 'ward-2');
      expect(updated.villageId, 'village-2');
      expect(updated.landTenureCode, 'LEASE');
      expect(updated.landTenureOther, isNull);
      expect(updated.farmingPractice, 'MIXED_FARMING');
      expect(updated.cropIds, ['crop-2']);
      expect(updated.farmPhoto!.fileName, 'replacement.png');
      expect(updated.boundaryPoints.first['latitude'], -7.1);
      expect(updated.boundaryCaptureMethod, 'GPS_TRACE');
      expect(updated.surveyDocument, isNull);
      expect(updated.locationIds['districtId'], 'district-2');
    },
  );

  testWidgets('editing preserves a restored farm area unit and measurement', (
    tester,
  ) async {
    final original = _farm('Legacy farm', areaUnit: 'HECTARES');
    final harness = await open(tester, [original]);
    await edit(tester, 0);
    expect(field('Farm area (hectares)'), findsOneWidget);
    await tap(tester, find.text('Save changes'));
    expect(harness.farms.single.toPayload(), original.toPayload());
  });

  testWidgets('edit and save work on a phone-sized screen', (tester) async {
    final harness = await open(tester, [_farm('Phone farm')]);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await edit(tester, 0);
    await tap(tester, find.text('Save changes'));
    expect(harness.farms, hasLength(1));
    expect(find.text('Edit farm'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cancel keeps the original and unfinished new-farm input', (
    tester,
  ) async {
    final original = _farm('First farm');
    final harness = await open(tester, [original]);
    await tester.enterText(
      find.descendant(
        of: field('Farm name (optional)'),
        matching: find.byType(TextField),
      ),
      'Unfinished new farm',
    );
    await edit(tester, 0);
    await tester.enterText(
      find.descendant(
        of: field('Farm name (optional)'),
        matching: find.byType(TextField),
      ),
      'Do not save',
    );
    await tap(tester, find.text('Cancel'));
    expect(identical(harness.farms.single, original), isTrue);
    expect(
      tester
          .widget<CustomTextField>(field('Farm name (optional)'))
          .controller!
          .text,
      'Unfinished new farm',
    );
  });

  testWidgets(
    'reopening a different farm resets dropdowns, documents and photo',
    (tester) async {
      await open(tester, [
        _farm('First farm'),
        _farm(
          'Second farm',
          ward: 'ward-2',
          village: 'village-2',
          tenure: 'LEASE',
          practice: 'MIXED_FARMING',
          crops: const ['crop-2'],
          attachments: false,
        ),
      ]);
      await edit(tester, 0);
      await tap(tester, find.text('Cancel'));
      await edit(tester, 1);
      expect(
        tester
            .widget<CustomTextField>(field('Farm name (optional)'))
            .controller!
            .text,
        'Second farm',
      );
      final dropdowns = tester.widgetList<StandardDropdownMenu>(
        find.descendant(
          of: editor(),
          matching: find.byType(StandardDropdownMenu),
        ),
      );
      expect(
        dropdowns
            .singleWhere((widget) => widget.label == 'Farm location ward')
            .initialSelection,
        'ward-2',
      );
      expect(
        dropdowns
            .singleWhere((widget) => widget.label == 'Village')
            .initialSelection,
        'village-2',
      );
      expect(
        dropdowns
            .singleWhere((widget) => widget.label == 'Land ownership')
            .initialSelection,
        'LEASE',
      );
      expect(
        dropdowns
            .singleWhere((widget) => widget.label == 'Farming practice')
            .initialSelection,
        'MIXED_FARMING',
      );
      expect(
        tester
            .widget<FarmerPhotoCaptureField>(
              find.descendant(
                of: editor(),
                matching: find.byType(FarmerPhotoCaptureField),
              ),
            )
            .initialFile,
        isNull,
      );
      expect(
        tester
            .widget<FarmBoundaryCaptureField>(
              find.descendant(
                of: editor(),
                matching: find.byType(FarmBoundaryCaptureField),
              ),
            )
            .value
            .surveyDocument,
        isNull,
      );
      expect(
        find.descendant(of: editor(), matching: find.byType(Image)),
        findsNothing,
      );
    },
  );

  testWidgets(
    'invalid changes stay in the editor and do not change stored farm',
    (tester) async {
      final original = _farm('First farm');
      final harness = await open(tester, [original]);
      await edit(tester, 0);
      await tester.enterText(
        find.descendant(
          of: field('Farm area (acres)'),
          matching: find.byType(TextField),
        ),
        '-1',
      );
      await tap(tester, find.text('Save changes'));
      expect(find.text('Edit farm'), findsOneWidget);
      expect(identical(harness.farms.single, original), isTrue);
      expect(find.textContaining('must be'), findsWidgets);
    },
  );
}

class _Harness extends StatefulWidget {
  const _Harness({super.key, required this.initial});
  final List<ProducerFarmDraft> initial;
  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late List<ProducerFarmDraft> farms = widget.initial;
  @override
  Widget build(BuildContext context) => ProducerFarmStep(
    operation: const OfflineOperation(
      id: 'op',
      code: 'OP',
      name: 'Operation',
      registrationType: OfflineRegistrationType.producer,
      operationType: OfflineOperationType.agent,
      wardIds: ['ward-1', 'ward-2'],
      wardNames: ['Ward One', 'Ward Two'],
      status: 'ACTIVE',
    ),
    crops: const [
      RegistrationReferenceOption(id: 'crop-1', label: 'Maize'),
      RegistrationReferenceOption(id: 'crop-2', label: 'Rice'),
    ],
    wards: const [
      RegistrationReferenceOption(id: 'ward-1', label: 'Ward One'),
      RegistrationReferenceOption(id: 'ward-2', label: 'Ward Two'),
    ],
    villages: const [
      RegistrationReferenceOption(
        id: 'village-1',
        label: 'Village One',
        wardId: 'ward-1',
      ),
      RegistrationReferenceOption(
        id: 'village-2',
        label: 'Village Two',
        wardId: 'ward-2',
        data: {
          'regionId': 'region-2',
          'districtId': 'district-2',
          'councilId': 'council-2',
        },
      ),
    ],
    farms: farms,
    onChanged: (value) => setState(() => farms = value),
  );
}
