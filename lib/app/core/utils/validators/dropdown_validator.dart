/// Dropdown / select-field validators
///
/// Works with [DropdownButtonFormField] (which accepts a `validator` callback).
/// Note: [DropdownMenu] does not natively support `validator`; validate its
/// backing state variable during form submission instead.
///
/// Usage:
///   validator: validateDropdown,
///   validator: (v) => validateDropdown(v, label: 'Land Ownership'),
library;

/// Validates that a dropdown value has been selected.
///
/// [label] — used in the error message (defaults to 'selection').
///
/// Returns `null` if a value is selected.
String? validateDropdown<T>(T? value, {String label = 'selection'}) {
  if (value == null || (value is String && value.trim().isEmpty)) {
    return 'Please select a $label';
  }
  return null;
}
