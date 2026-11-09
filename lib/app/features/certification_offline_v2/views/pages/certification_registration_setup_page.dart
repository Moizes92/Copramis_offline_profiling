import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/core/services/navigation/app_router.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/certification_registration_setup.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class CertificationRegistrationSetupPage extends StatefulWidget {
  const CertificationRegistrationSetupPage({super.key, required this.operation});
  final OfflineOperation operation;

  @override
  State<CertificationRegistrationSetupPage> createState() => _CertificationRegistrationSetupPageState();
}

class _CertificationRegistrationSetupPageState extends State<CertificationRegistrationSetupPage> {
  ProfileChoice _profileChoice = ProfileChoice.newProfile;
  AccountChoice _accountChoice = AccountChoice.noAccount;
  final _identityController = TextEditingController();

  @override
  void dispose() { _identityController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Registration setup')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.operation.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      const Text('Choose the record path before entering registration details.', style: TextStyle(color: AppTheme.textSecondary)),
      const SizedBox(height: 24),
      const Text('Certification profile', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      _ChoiceCard<ProfileChoice>(value: ProfileChoice.newProfile, groupValue: _profileChoice, title: 'Create new profile', subtitle: 'Capture full person or business details.', onChanged: (value) => setState(() => _profileChoice = value)),
      _ChoiceCard<ProfileChoice>(value: ProfileChoice.existingProfile, groupValue: _profileChoice, title: 'Existing profile', subtitle: 'Use NIN or TIN to confirm an existing profile online.', onChanged: (value) => setState(() => _profileChoice = value)),
      _ChoiceCard<ProfileChoice>(value: ProfileChoice.knownOffline, groupValue: _profileChoice, title: 'Known profile while offline', subtitle: 'Save the identifier; the server confirms it on upload.', onChanged: (value) => setState(() => _profileChoice = value)),
      if (_profileChoice != ProfileChoice.newProfile) ...[
        const SizedBox(height: 8),
        TextField(controller: _identityController, decoration: const InputDecoration(labelText: 'NIN or TIN', hintText: 'Enter the known identifier')),
      ],
      const SizedBox(height: 24),
      const Text('COPRA MIS account', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      _ChoiceCard<AccountChoice>(value: AccountChoice.noAccount, groupValue: _accountChoice, title: 'No account needed', subtitle: 'Register without creating app access.', onChanged: (value) => setState(() => _accountChoice = value)),
      _ChoiceCard<AccountChoice>(value: AccountChoice.existingAccount, groupValue: _accountChoice, title: 'Link existing account', subtitle: 'Capture the account identifier in the next step.', onChanged: (value) => setState(() => _accountChoice = value)),
      _ChoiceCard<AccountChoice>(value: AccountChoice.createAccount, groupValue: _accountChoice, title: 'Create account', subtitle: 'Capture contact details for a new COPRA MIS account.', onChanged: (value) => setState(() => _accountChoice = value)),
      const SizedBox(height: 28),
      FilledButton(onPressed: _continue, child: const Text('Continue')),
    ])),
  );

  void _continue() {
    if (_profileChoice != ProfileChoice.newProfile && _identityController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter the NIN or TIN to continue.')));
      return;
    }
    context.push(Routes.certificationRegistrationForm, extra: CertificationRegistrationSetup(
      operation: widget.operation,
      profileChoice: _profileChoice,
      accountChoice: _accountChoice,
      identityNumber: _identityController.text.trim(),
    ));
  }
}

class _ChoiceCard<T> extends StatelessWidget {
  const _ChoiceCard({required this.value, required this.groupValue, required this.title, required this.subtitle, required this.onChanged});
  final T value; final T groupValue; final String title; final String subtitle; final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Card(child: RadioListTile<T>(value: value, groupValue: groupValue, onChanged: (selected) { if (selected != null) onChanged(selected); }, title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(subtitle)));
}
