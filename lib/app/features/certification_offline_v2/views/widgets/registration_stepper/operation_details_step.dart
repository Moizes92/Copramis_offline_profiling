import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
import 'package:flutter/material.dart';

class RegistrationOperationDetailsStep extends StatelessWidget {
  const RegistrationOperationDetailsStep({
    super.key,
    required this.operationName,
    required this.amcos,
    required this.amcosId,
    required this.dynamicFields,
    required this.dynamicControllers,
    required this.notes,
    required this.belongsToAmcos,
    required this.onAmcosChanged,
    required this.onBelongsToAmcosChanged,
  });
  final String operationName;
  final List<RegistrationReferenceOption> amcos;
  final String? amcosId;
  final List<RegistrationReferenceOption> dynamicFields;
  final Map<String, TextEditingController> dynamicControllers;
  final TextEditingController notes;
  final bool belongsToAmcos;
  final ValueChanged<String?> onAmcosChanged;
  final ValueChanged<bool> onBelongsToAmcosChanged;

  @override
  Widget build(BuildContext context) => RegistrationStepBody(
    title: 'Operation details',
    subtitle: 'Complete the fields configured for $operationName.',
    child: Column(
      children: [
        if (amcos.isNotEmpty) ...[
          BinaryRegistrationChoice(
            value: belongsToAmcos,
            yes: 'This producer belongs to an AMCOS',
            no: 'Leave unchecked when the producer is not an AMCOS member.',
            onChanged: onBelongsToAmcosChanged,
          ),
          const SizedBox(height: 14),
          if (belongsToAmcos) ...[
            StandardDropdownMenu(
              label: 'Primary AMCOS',
              hintText: 'Select AMCOS',
              initialSelection: amcosId,
              options: amcos
                  .map(
                    (item) => DropdownOption(value: item.id, label: item.label),
                  )
                  .toList(),
              onSelected: onAmcosChanged,
            ),
            const SizedBox(height: 14),
          ],
        ],
        ...dynamicFields.expand(
          (field) => [
            CustomTextField(
              controller: dynamicControllers[field.id],
              labelText: field.label,
            ),
            const SizedBox(height: 14),
          ],
        ),
        CustomTextField(
          controller: notes,
          maxLines: 4,
          labelText: 'Additional operation details (optional)',
        ),
        const SizedBox(height: 20),
        const RegistrationHelperText(
          'Use Back to review steps, then save this registration for sync.',
        ),
      ],
    ),
  );
}
