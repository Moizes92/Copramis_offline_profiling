import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
import 'package:flutter/material.dart';

class RegistrationAccountStep extends StatelessWidget {
  const RegistrationAccountStep({
    super.key,
    required this.subject,
    required this.hasAccount,
    required this.username,
    required this.email,
    required this.phone,
    required this.identityType,
    required this.identityValue,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.onChoiceChanged,
    required this.onIdentityTypeChanged,
  });
  final String subject;
  final bool hasAccount;
  final TextEditingController username;
  final TextEditingController email;
  final TextEditingController phone;
  final String identityType;
  final TextEditingController identityValue;
  final TextEditingController firstName;
  final TextEditingController middleName;
  final TextEditingController lastName;
  final ValueChanged<bool> onChoiceChanged;
  final ValueChanged<String> onIdentityTypeChanged;

  @override
  Widget build(BuildContext context) => RegistrationStepBody(
    title: 'Account',
    subtitle: 'Does this $subject already have a COPRA Portal account?',
    child: Column(
      children: [
        BinaryRegistrationChoice(
          value: hasAccount,
          yes: 'I already have a COPRA Portal account',
          no: 'Leave unchecked to create an account when this registration syncs.',
          onChanged: onChoiceChanged,
        ),
        const SizedBox(height: 20),
        if (hasAccount) ...[
          CustomTextField(controller: username, labelText: 'Username'),
          const RegistrationHelperText(
            'The username will be verified when this registration syncs.',
          ),
        ] else ...[
          StandardDropdownMenu(
            label: 'Identity type',
            hintText: 'Select identity type',
            initialSelection: identityType,
            options: const [
              DropdownOption(value: 'NIN', label: 'NIDA number'),
              DropdownOption(value: 'TIN', label: 'TIN number'),
            ],
            onSelected: (value) => onIdentityTypeChanged(value ?? 'NIN'),
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: identityValue,
            labelText: '$identityType number',
          ),
          const SizedBox(height: 14),
          CustomTextField(controller: firstName, labelText: 'First name'),
          const SizedBox(height: 14),
          CustomTextField(
            controller: middleName,
            labelText: 'Middle name (optional)',
          ),
          const SizedBox(height: 14),
          CustomTextField(controller: lastName, labelText: 'Last name'),
          const SizedBox(height: 14),
          CustomTextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            labelText: 'Email address',
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            labelText: 'Phone number',
          ),
          const RegistrationHelperText(
            'The account is provisioned securely when this registration syncs.',
          ),
        ],
      ],
    ),
  );
}
