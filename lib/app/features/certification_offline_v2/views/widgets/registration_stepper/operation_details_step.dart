import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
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
    required this.onAmcosChanged,
  });
  final String operationName;
  final List<RegistrationReferenceOption> amcos;
  final String? amcosId;
  final List<RegistrationReferenceOption> dynamicFields;
  final Map<String, TextEditingController> dynamicControllers;
  final TextEditingController notes;
  final ValueChanged<String?> onAmcosChanged;

  @override
  Widget build(BuildContext context) => RegistrationStepBody(
    title: 'Operation details',
    subtitle: 'Complete the fields configured for $operationName.',
    child: Column(
      children: [
        if (amcos.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            initialValue: amcosId,
            decoration: const InputDecoration(labelText: 'AMCOS'),
            items: amcos
                .map(
                  (item) =>
                      DropdownMenuItem(value: item.id, child: Text(item.label)),
                )
                .toList(),
            onChanged: onAmcosChanged,
          ),
          const SizedBox(height: 14),
        ],
        ...dynamicFields.expand(
          (field) => [
            TextField(
              controller: dynamicControllers[field.id],
              decoration: InputDecoration(labelText: field.label),
            ),
            const SizedBox(height: 14),
          ],
        ),
        TextField(
          controller: notes,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Additional operation details (optional)',
          ),
        ),
        const SizedBox(height: 20),
        const RegistrationHelperText(
          'Use Back to review steps, then save this registration for sync.',
        ),
      ],
    ),
  );
}
