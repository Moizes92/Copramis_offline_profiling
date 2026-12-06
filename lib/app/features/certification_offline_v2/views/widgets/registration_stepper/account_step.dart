import 'registration_issue.dart';
import 'package:copramis_tool/app/core/utils/validators/identifier_input_formatter.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/core/utils/validators/certification_v2_phone.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
import 'package:material_ui/material_ui.dart';

class RegistrationAccountStep extends StatelessWidget {
  const RegistrationAccountStep({
    super.key,
    required this.subject,
    required this.hasAccount,
    required this.username,
    required this.existingEmail,
    required this.useEmail,
    required this.onContactTypeChanged,
    required this.email,
    required this.phone,
    required this.identityType,
    required this.identityValue,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.sex,
    required this.ageGroup,
    required this.onChoiceChanged,
    required this.onIdentityTypeChanged,
    required this.onSexChanged,
    required this.onAgeGroupChanged,
  });
  final String subject;
  final bool hasAccount;
  final TextEditingController username;
  final TextEditingController existingEmail;
  final bool useEmail;
  final ValueChanged<bool> onContactTypeChanged;
  final TextEditingController email;
  final TextEditingController phone;
  final String? identityType;
  final TextEditingController identityValue;
  final TextEditingController firstName;
  final TextEditingController middleName;
  final TextEditingController lastName;
  final String? sex;
  final String? ageGroup;
  final ValueChanged<bool> onChoiceChanged;
  final ValueChanged<String?> onIdentityTypeChanged;
  final ValueChanged<String?> onSexChanged;
  final ValueChanged<String?> onAgeGroupChanged;

  @override
  Widget build(BuildContext context) => RegistrationStepBody(
    title: 'Account details',
    subtitle: 'Does this $subject already have a COPRA Portal account?',
    titleAlignment: TextAlign.center,
    titleFontSize: 20,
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
          RadioGroup<bool>(
            groupValue: useEmail,
            onChanged: (value) {
              if (value != null) onContactTypeChanged(value);
            },
            child: Row(
              children: const [
                Expanded(
                  child: RadioListTile<bool>(
                    value: false,
                    title: Text('Phone', style: TextStyle(fontSize: 14)),
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppTheme.primary,
                  ),
                ),
                Expanded(
                  child: RadioListTile<bool>(
                    value: true,
                    title: Text('Email', style: TextStyle(fontSize: 14)),
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.username',
            key: ValueKey(useEmail),
            child: CustomTextField(
              controller: useEmail ? existingEmail : username,
              keyboardType: useEmail
                  ? TextInputType.emailAddress
                  : TextInputType.phone,
              labelText: useEmail ? 'Account email' : 'Account phone number',
              hintText: useEmail ? 'name@example.com' : '255712345678',
              inputFormatters: useEmail ? null : [identifierInputFormatter(12)],
              prefixIcon: Icon(
                useEmail ? Icons.email_outlined : Icons.phone_outlined,
              ),
            ),
          ),
          const RegistrationHelperText(
            'The phone number or email will be verified when this registration syncs.',
          ),
        ] else ...[
          RegistrationField(
            'account.phone',
            child: CustomTextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              labelText: 'Phone number',
              prefixIcon: const Icon(Icons.phone_outlined),
              inputFormatters: CertificationV2Phone.inputFormatters,
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.firstName',
            child: CustomTextField(
              controller: firstName,
              labelText: 'First name',
              hintText: 'Enter first name',
              prefixIcon: const Icon(Icons.person_outline),
              keyboardType: TextInputType.name,
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.middleName',
            child: CustomTextField(
              controller: middleName,
              labelText: 'Middle name (optional)',
              hintText: 'Enter middle name',
              prefixIcon: const Icon(Icons.person_outline),
              keyboardType: TextInputType.name,
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.lastName',
            child: CustomTextField(
              controller: lastName,
              labelText: 'Last name',
              hintText: 'Enter last name',
              prefixIcon: const Icon(Icons.person_outline),
              keyboardType: TextInputType.name,
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.email',
            child: CustomTextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              labelText: 'Email address (optional)',
              hintText: 'Enter email address',
              prefixIcon: const Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.sex',
            child: _SexRadioField(value: sex, onChanged: onSexChanged),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.ageGroup',
            child: StandardDropdownMenu(
              label: 'Age group',
              hintText: 'Select age group',
              initialSelection: ageGroup,
              leadingIcon: const Icon(Icons.calendar_today_outlined),
              options: const [
                DropdownOption(value: 'YOUNG_ADULTHOOD', label: '18–33 years'),
                DropdownOption(
                  value: 'EARLY_MIDDLE_ADULTHOOD',
                  label: '34–49 years',
                ),
                DropdownOption(
                  value: 'LATE_MIDDLE_ADULTHOOD',
                  label: '50–65 years',
                ),
                DropdownOption(value: 'OLD', label: '66–81 years'),
                DropdownOption(value: 'ELDERLY', label: '82–120 years'),
              ],
              onSelected: onAgeGroupChanged,
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.identityType',
            child: StandardDropdownMenu(
              label: 'Identity type (optional)',
              hintText: 'Select identity type',
              initialSelection: identityType,
              options: const [
                DropdownOption(value: 'NIN', label: 'NIDA number'),
                DropdownOption(value: 'TIN', label: 'TIN number'),
              ],
              onSelected: onIdentityTypeChanged,
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'account.identityValue',
            child: CustomTextField(
              controller: identityValue,
              keyboardType: TextInputType.number,
              inputFormatters: identityType == null
                  ? null
                  : [identifierInputFormatter(identityType == 'TIN' ? 9 : 20)],
              labelText: identityType == null
                  ? 'Identity number (optional)'
                  : '$identityType number (optional)',
              hintText: identityType == null
                  ? 'Enter identity number'
                  : 'Enter $identityType number',
              prefixIcon: const Icon(Icons.badge_outlined),
            ),
          ),
          const RegistrationHelperText(
            'The account is provisioned securely when this registration syncs.',
          ),
        ],
      ],
    ),
  );
}

class _SexRadioField extends StatelessWidget {
  const _SexRadioField({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.grey.shade300),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.wc, size: 20, color: Colors.black45),
            const SizedBox(width: 8),
            Text(
              'Gender',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade700),
            ),
          ],
        ),
        const SizedBox(height: 4),
        RadioGroup<String>(
          groupValue: value,
          onChanged: onChanged,
          child: Row(
            children: [_option('MALE', 'Male'), _option('FEMALE', 'Female')],
          ),
        ),
      ],
    ),
  );

  Widget _option(String optionValue, String label) => Expanded(
    child: InkWell(
      onTap: () => onChanged(optionValue),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          Radio<String>(
            value: optionValue,
            activeColor: AppTheme.primary,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
          Text(label),
        ],
      ),
    ),
  );
}
