import 'registration_issue.dart';
import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/party_document_requirement.dart';
import 'package:copramis_tool/app/shared/widgets/forms/document_upload_field.dart';
import 'package:material_ui/material_ui.dart';

class PartyDocumentsSection extends StatelessWidget {
  const PartyDocumentsSection({
    super.key,
    required this.requirements,
    required this.files,
    required this.onChanged,
  });

  final List<PartyDocumentRequirement> requirements;
  final Map<String, FileUploadResult?> files;
  final ValueChanged<Map<String, FileUploadResult?>> onChanged;

  @override
  Widget build(BuildContext context) {
    if (requirements.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Text(
          'Supporting documents',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Attach the documents required for this profile.',
          style: TextStyle(fontSize: 13, color: Colors.black54),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        for (final requirement in requirements) ...[
          RegistrationField(
            'profile.document.${requirement.code}',
            child: DocumentUploadField(
              key: ValueKey(requirement.code),
              labelText: requirement.name,
              helpText: requirement.description,
              required: requirement.required,
              initialFile: files[requirement.code],
              onFileChanged: (file) {
                final changed = {...files, requirement.code: file};
                onChanged(changed);
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
