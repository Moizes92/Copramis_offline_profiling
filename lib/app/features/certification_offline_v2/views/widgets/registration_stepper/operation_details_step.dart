import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/application_field_documents_section.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/local_amcos_picker.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/operation_dynamic_attribute_field.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/shared/widgets/forms/farmer_photo_capture_field.dart';
import 'package:flutter/material.dart';

class RegistrationOperationDetailsStep extends StatelessWidget {
  const RegistrationOperationDetailsStep({
    super.key,
    required this.operationName,
    required this.operationId,
    required this.amcos,
    required this.amcosId,
    required this.dynamicFields,
    required this.dynamicControllers,
    required this.documentFields,
    required this.documentFiles,
    required this.isProducer,
    required this.producerPhoto,
    required this.belongsToAmcos,
    required this.onAmcosChanged,
    required this.onBelongsToAmcosChanged,
    required this.onDocumentsChanged,
    required this.onProducerPhotoChanged,
    this.showErrors = false,
    this.validationTrigger = 0,
  });
  final String operationName;
  final String operationId;
  final List<RegistrationReferenceOption> amcos;
  final String? amcosId;
  final List<RegistrationReferenceOption> dynamicFields;
  final Map<String, TextEditingController> dynamicControllers;
  final List<RegistrationReferenceOption> documentFields;
  final Map<String, FileUploadResult?> documentFiles;
  final bool isProducer;
  final FileUploadResult? producerPhoto;
  final bool belongsToAmcos;
  final ValueChanged<String?> onAmcosChanged;
  final ValueChanged<bool> onBelongsToAmcosChanged;
  final ValueChanged<Map<String, FileUploadResult?>> onDocumentsChanged;
  final ValueChanged<FileUploadResult?> onProducerPhotoChanged;
  final bool showErrors;
  final int validationTrigger;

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
            LocalAmcosPicker(
              operationId: operationId,
              options: amcos,
              selectedId: amcosId,
              onSelected: onAmcosChanged,
              errorText: showErrors && amcosId == null
                  ? 'Select the primary AMCOS.'
                  : null,
            ),
            const SizedBox(height: 14),
          ],
        ],
        if (isProducer) ...[
          FarmerPhotoCaptureField(
            labelText: 'Producer photo',
            helpText: 'Optional photo of the producer for this registration.',
            initialFile: producerPhoto,
            onFileChanged: onProducerPhotoChanged,
          ),
          const SizedBox(height: 20),
        ],
        ...dynamicFields.expand(
          (field) => [
            OperationDynamicAttributeField(
              key: ValueKey(field.id),
              field: field,
              controller: dynamicControllers[field.id]!,
              showErrors: showErrors,
              validationTrigger: validationTrigger,
            ),
            const SizedBox(height: 14),
          ],
        ),
        ApplicationFieldDocumentsSection(
          fields: documentFields,
          files: documentFiles,
          onChanged: onDocumentsChanged,
          showErrors: showErrors,
        ),
        const SizedBox(height: 6),
        const RegistrationHelperText(
          'Use Back to review steps, then save this registration for sync.',
        ),
      ],
    ),
  );
}
