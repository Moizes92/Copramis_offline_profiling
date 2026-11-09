import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:flutter/material.dart';

class RegistrationAccountStep extends StatelessWidget {
  const RegistrationAccountStep({
    super.key,
    required this.subject,
    required this.hasAccount,
    required this.username,
    required this.email,
    required this.phone,
    required this.onChoiceChanged,
  });
  final String subject;
  final bool hasAccount;
  final TextEditingController username;
  final TextEditingController email;
  final TextEditingController phone;
  final ValueChanged<bool> onChoiceChanged;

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
        CustomTextField(controller: username, labelText: 'Username'),
        if (hasAccount)
          const RegistrationHelperText(
            'The username will be verified when this registration syncs.',
          )
        else ...[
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
