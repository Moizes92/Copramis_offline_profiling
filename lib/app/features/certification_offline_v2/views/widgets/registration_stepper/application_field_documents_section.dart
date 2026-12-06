import 'registration_issue.dart';
import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/shared/widgets/forms/document_upload_field.dart';
import 'package:material_ui/material_ui.dart';

/// Operation document fields configured by Certification Service.
class ApplicationFieldDocumentsSection extends StatelessWidget {
  const ApplicationFieldDocumentsSection({
    super.key,
    required this.fields,
    required this.files,
    required this.onChanged,
  });

  final List<RegistrationReferenceOption> fields;
  final Map<String, FileUploadResult?> files;
  final ValueChanged<Map<String, FileUploadResult?>> onChanged;

  @override
  Widget build(BuildContext context) {
    if (fields.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Operation documents',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Attach the documents configured for the selected operation.',
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
        const SizedBox(height: 14),
        for (final field in fields) ...[
          RegistrationField(
            'details.document.${field.id}',
            child: DocumentUploadField(
              key: ValueKey(field.id),
              labelText: field.label,
              required: field.data['isRequired'] == true,
              initialFile: files[field.id],
              onFileChanged: (file) => onChanged({...files, field.id: file}),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
