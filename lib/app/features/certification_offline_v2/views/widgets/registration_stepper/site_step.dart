import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/producer_farm_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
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
    this.wards = const [],
    this.farms = const [],
    this.onFarmsChanged,
    this.showErrors = false,
    this.validationTrigger = 0,
  });
  final OfflineOperation operation;
  final bool isProducer;
  final String? wardId;
  final TextEditingController siteName;
  final TextEditingController cropsOrActivities;
  final ValueChanged<String?> onWardChanged;
  final List<RegistrationReferenceOption> crops;
  final List<RegistrationReferenceOption> villages;
  final List<RegistrationReferenceOption> wards;
  final List<ProducerFarmDraft> farms;
  final ValueChanged<List<ProducerFarmDraft>>? onFarmsChanged;
  final bool showErrors;
  final int validationTrigger;

  @override
  Widget build(BuildContext context) {
    if (isProducer) {
      return ProducerFarmStep(
        operation: operation,
        crops: crops,
        villages: villages,
        wards: wards,
        farms: farms,
        onChanged: onFarmsChanged!,
        showErrors: showErrors,
        validationTrigger: validationTrigger,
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
          StandardDropdownMenu(
            key: ValueKey(wardId),
            label: 'Permitted ward',
            hintText: 'Select ward',
            initialSelection: wardId,
            options: wards
                .map(
                  (ward) => DropdownOption(value: ward.id, label: ward.label),
                )
                .toList(),
            onSelected: onWardChanged,
            errorText: showErrors && wardId == null
                ? 'Select a permitted ward.'
                : null,
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: siteName,
            labelText: '$label name',
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter the $label name.'
                : null,
            validationTrigger: validationTrigger,
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: cropsOrActivities,
            maxLines: 3,
            labelText: isProducer
                ? 'Crops and farm details'
                : 'Warehouse activities',
            validationTrigger: validationTrigger,
          ),
        ],
      ),
    );
  }
}
