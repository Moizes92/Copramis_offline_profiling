/// Generic required-field validator
///
/// Use this when a field must simply not be blank and has no other format rules.
///
/// Usage:
///   validator: validateRequired,
///   validator: (v) => validateRequired(v, label: 'Farm Location'),
library;

/// Validates that a text field is not empty.
///
/// [label] is used in the error message (defaults to 'This field').
///
/// Returns `null` if valid.
String? validateRequired(String? value, {String label = 'This field'}) {
  if (value == null || value.trim().isEmpty) {
    return '$label is required';
  }
  return null;
}
