import 'dart:convert';

import 'numeric_validator.dart';

String? validateOperationField(
  String value, {
  required String label,
  required String type,
  required bool required,
  List<String> options = const [],
}) {
  final text = value.trim();
  if (text.isEmpty) return required ? 'Complete $label.' : null;
  switch (type) {
    case 'NUMBER':
      return validateNumeric(text, label: label);
    case 'DATE':
      final date = DateTime.tryParse(text);
      final valid =
          date != null &&
          RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) &&
          date.toIso8601String().substring(0, 10) == text;
      return valid ? null : 'Select a valid date for $label.';
    case 'BOOLEAN':
      return text == 'true' || text == 'false'
          ? null
          : 'Choose Yes or No for $label.';
    case 'SELECT':
      return options.contains(text)
          ? null
          : 'Select an available option for $label.';
    case 'MULTI_SELECT':
      Object? decoded;
      try {
        decoded = jsonDecode(text);
      } on FormatException {
        // Earlier drafts may store a single selection as plain text.
        decoded = [text];
      }
      if (decoded is! List || decoded.any((item) => !options.contains(item))) {
        return 'Select available options for $label.';
      }
      return required && decoded.isEmpty
          ? 'Select at least one option for $label.'
          : null;
    default:
      return null;
  }
}
