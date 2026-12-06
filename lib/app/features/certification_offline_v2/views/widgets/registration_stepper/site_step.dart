import 'registration_issue.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/warehouse_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/producer_farm_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/warehouse_step.dart';
import 'package:material_ui/material_ui.dart';

class RegistrationSiteStep extends StatelessWidget {
  const RegistrationSiteStep({
    super.key,
    required this.operation,
    required this.isProducer,
    required this.editorKey,
    required this.draftValues,
    required this.onEditorChanged,
    this.crops = const [],
    this.villages = const [],
    this.wards = const [],
    this.farms = const [],
    this.onFarmsChanged,
    this.warehouses = const [],
    this.warehouseActivities = const [],
    this.onWarehousesChanged,
  });
  final OfflineOperation operation;
  final bool isProducer;
  final GlobalKey<RegistrationSiteEditorState> editorKey;
  final Map<String, dynamic> draftValues;
  final VoidCallback onEditorChanged;
  final List<RegistrationReferenceOption> crops;
  final List<RegistrationReferenceOption> villages;
  final List<RegistrationReferenceOption> wards;
  final List<ProducerFarmDraft> farms;
  final ValueChanged<List<ProducerFarmDraft>>? onFarmsChanged;
  final List<WarehouseDraft> warehouses;
  final List<RegistrationReferenceOption> warehouseActivities;
  final ValueChanged<List<WarehouseDraft>>? onWarehousesChanged;

  @override
  Widget build(BuildContext context) {
    if (isProducer) {
      return ProducerFarmStep(
        key: editorKey,
        initialDraft: draftValues,
        onInputChanged: onEditorChanged,
        operation: operation,
        crops: crops,
        villages: villages,
        wards: wards,
        farms: farms,
        onChanged: onFarmsChanged!,
      );
    }
    return WarehouseStep(
      key: editorKey,
      initialDraft: draftValues,
      onInputChanged: onEditorChanged,
      wards: wards,
      villages: villages,
      activities: warehouseActivities,
      warehouses: warehouses,
      onChanged: onWarehousesChanged!,
    );
  }
}
