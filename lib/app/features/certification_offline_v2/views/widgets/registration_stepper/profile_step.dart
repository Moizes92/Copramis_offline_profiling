import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:flutter/material.dart';

class RegistrationProfileStep extends StatelessWidget {
  const RegistrationProfileStep({
    super.key,
    required this.subject,
    required this.hasProfile,
    required this.identityType,
    required this.identityNumber,
    required this.fullName,
    required this.phone,
    required this.onChoiceChanged,
    required this.onIdentityTypeChanged,
  });
  final String subject;
  final bool hasProfile;
  final String identityType;
  final TextEditingController identityNumber;
  final TextEditingController fullName;
  final TextEditingController phone;
  final ValueChanged<bool> onChoiceChanged;
  final ValueChanged<String> onIdentityTypeChanged;

  @override
  Widget build(BuildContext context) => RegistrationStepBody(
    title: 'Profile',
    subtitle: 'Does this $subject already have a COPRA profile?',
    child: Column(
      children: [
        BinaryRegistrationChoice(
          value: hasProfile,
          yes: 'Yes, find existing profile',
          no: 'No, create a profile',
          onChanged: onChoiceChanged,
        ),
        const SizedBox(height: 20),
        if (hasProfile) ...[
          Wrap(
            spacing: 8,
            children: ['NIDA', 'TIN', 'BRELA']
                .map(
                  (type) => ChoiceChip(
                    label: Text(type),
                    selected: identityType == type,
                    onSelected: (_) => onIdentityTypeChanged(type),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: identityNumber,
            decoration: InputDecoration(labelText: '$identityType number'),
          ),
          const RegistrationHelperText(
            'The profile is verified and linked when this registration syncs.',
          ),
        ] else ...[
          TextField(
            controller: fullName,
            decoration: const InputDecoration(
              labelText: 'Full name or business name',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone number'),
          ),
        ],
      ],
    ),
  );
}
