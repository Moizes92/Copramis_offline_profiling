import 'package:flutter/material.dart';

import '../../models/stock_models.dart';
import 'stock_activity_section.dart';
import 'stock_form_section.dart';
import 'stock_grower_selector.dart';
import 'stock_location_capture.dart';
import 'stock_submission_actions.dart';
import 'stock_trace_details_section.dart';

class StockEventEditorBody extends StatelessWidget {
  const StockEventEditorBody({
    super.key,
    required this.formKey,
    required this.forms,
    required this.growers,
    required this.grower,
    required this.notes,
    required this.dateLabel,
    required this.onPickDate,
    required this.formSections,
    required this.eventTypeId,
    required this.activityId,
    required this.methodIds,
    required this.onGrowerChanged,
    required this.onActivityChanged,
    required this.onMethodChanged,
    required this.latitude,
    required this.longitude,
    required this.isCapturingLocation,
    this.locationError,
    required this.isSaving,
    required this.onSaveDraft,
    required this.onSave,
  });
  final GlobalKey<FormState> formKey;
  final List<StockFormConfig> forms;
  final List<Map<String, dynamic>> growers;
  final StockGrowerSelection? grower;
  final TextEditingController notes;
  final String dateLabel;
  final VoidCallback onPickDate;
  final List<Widget> formSections;
  final String eventTypeId;
  final String? activityId;
  final Set<String> methodIds;
  final ValueChanged<StockGrowerSelection?> onGrowerChanged;
  final ValueChanged<String?> onActivityChanged;
  final ValueChanged<String> onMethodChanged;
  final double? latitude;
  final double? longitude;
  final bool isCapturingLocation;
  final String? locationError;
  final bool isSaving;
  final VoidCallback onSaveDraft;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Form(
      key: formKey,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              children: [
                StockFormSection(
                  title: 'Grower and crop',
                  icon: Icons.agriculture_outlined,
                  children: [
                    StockGrowerSelector(
                      growers: growers,
                      selection: grower,
                      onChanged: onGrowerChanged,
                    ),
                  ],
                ),
                StockLocationCapture(
                  latitude: latitude,
                  longitude: longitude,
                  isCapturing: isCapturingLocation,
                  error: locationError,
                ),
                const SizedBox(height: 12),
                StockFormSection(
                  title: 'Event details',
                  icon: Icons.event_note_outlined,
                  children: [
                    StockTraceDetailsSection(
                      notesController: notes,
                      eventDateLabel: dateLabel,
                      onPickDate: onPickDate,
                    ),
                  ],
                ),
                ...formSections,
                StockActivitySection(
                  eventTypeId: eventTypeId,
                  selectedActivityId: activityId,
                  selectedMethodIds: methodIds,
                  onActivityChanged: onActivityChanged,
                  onMethodChanged: onMethodChanged,
                ),
              ],
            ),
          ),
          StockSubmissionActions(
            isSaving: isSaving,
            onSaveDraft: onSaveDraft,
            onSave: onSave,
          ),
        ],
      ),
    ),
  );
}
