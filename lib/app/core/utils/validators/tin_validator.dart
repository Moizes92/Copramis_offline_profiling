/// TIN (Tax Identification Number) validator
///
/// Usage:
///   validator: validateTin,
///   validator: (v) => validateTin(v, required: false),
library;

import 'nin_validator.dart';

/// Validates a TIN (Tax Identification Number).
///
/// A TIN must contain exactly 9 digits. Spaces and hyphens are accepted for display.
/// Pass [required: false] for optional TIN fields.
///
/// Returns `null` if valid.
String? validateTin(String? value, {bool required = true}) {
  final trimmed = normalizeIdentifier(value ?? '');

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
