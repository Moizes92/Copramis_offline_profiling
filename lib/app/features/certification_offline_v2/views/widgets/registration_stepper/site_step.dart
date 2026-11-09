import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/producer_farm_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:flutter/material.dart';

class RegistrationSiteStep extends StatelessWidget {
  const RegistrationSiteStep({
    super.key,
    required this.operation,
    required this.isProducer,
    required this.wardId,
    required this.siteName,
    required this.cropsOrActivities,
    required this.onWardChanged,
    this.crops = const [],
    this.villages = const [],
    this.farms = const [],
    this.onFarmsChanged,
  });
  final OfflineOperation operation;
  final bool isProducer;
  final String? wardId;
  final TextEditingController siteName;
  final TextEditingController cropsOrActivities;
  final ValueChanged<String?> onWardChanged;
  final List<RegistrationReferenceOption> crops;
  final List<RegistrationReferenceOption> villages;
  final List<ProducerFarmDraft> farms;
  final ValueChanged<List<ProducerFarmDraft>>? onFarmsChanged;

  @override
  Widget build(BuildContext context) {
    if (isProducer) {
      return ProducerFarmStep(
        operation: operation,
        crops: crops,
        villages: villages,
        farms: farms,
        onChanged: onFarmsChanged!,
      );
    }
    final label = isProducer ? 'Farm' : 'Warehouse';
    return RegistrationStepBody(
      title: label,
      subtitle: isProducer
          ? 'Capture the producer’s farm.'
          : 'Capture the warehouse details.',
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            initialValue: wardId,
            decoration: const InputDecoration(labelText: 'Permitted ward'),
            items: List.generate(
              operation.wardIds.length,
              (index) => DropdownMenuItem(
                value: operation.wardIds[index],
                child: Text(
                  index < operation.wardNames.length
                      ? operation.wardNames[index]
                      : 'Ward ${index + 1}',
                ),
              ),
            ),
            onChanged: onWardChanged,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: siteName,
            decoration: InputDecoration(labelText: '$label name'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: cropsOrActivities,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: isProducer
                  ? 'Crops and farm details'
                  : 'Warehouse activities',
            ),
          ),
        ],
      ),
    );
  }
}
