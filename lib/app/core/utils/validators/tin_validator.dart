/// TIN (Tax Identification Number) validator
///
/// Usage:
///   validator: validateTin,
///   validator: (v) => validateTin(v, required: false),
library;

/// Validates a TIN (Tax Identification Number).
///
/// A TIN must be between 5 and 20 alphanumeric characters.
/// Pass [required: false] for optional TIN fields.
///
/// Returns `null` if valid.
String? validateTin(String? value, {bool required = true}) {
  final trimmed = value?.trim() ?? '';

  if (trimmed.isEmpty) {
    return required ? 'TIN number is required' : null;
  }

  // TIN: exactly 9 digits only
  final tinRegex = RegExp(r'^\d{9}$');

  if (!tinRegex.hasMatch(trimmed)) {
    return 'TIN number must be exactly 9 digits';
  }

  return null;
}
