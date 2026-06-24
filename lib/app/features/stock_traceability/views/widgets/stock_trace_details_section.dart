import 'package:flutter/material.dart';

import '../../../../shared/widgets/forms/custom_text_field.dart';

class StockTraceDetailsSection extends StatelessWidget {
  const StockTraceDetailsSection({
    super.key,
    required this.traceCodeController,
    required this.notesController,
    required this.eventDateLabel,
    required this.onPickDate,
  });

  final TextEditingController traceCodeController;
  final TextEditingController notesController;
  final String eventDateLabel;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CustomTextField(
          controller: traceCodeController,
          labelText: 'Trace Code',
          textInputAction: TextInputAction.next,
          prefixIcon: const Icon(Icons.tag_outlined, size: 20),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Trace code is required';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: onPickDate,
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Event Date',
              prefixIcon: Icon(Icons.calendar_today_outlined),
            ),
            child: Text(eventDateLabel),
          ),
        ),
        const SizedBox(height: 12),
        CustomTextField(
          controller: notesController,
          labelText: 'Notes',
          maxLines: 4,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
        ),
      ],
    );
  }
}
