/// Physical address validators
///
/// Usage:
///   validator: validateAddress,
///   validator: (v) => validateAddress(v, minLength: 10),
library;

/// Validates a physical address field.
///
/// [minLength] — minimum characters required for a meaningful address
///               (defaults to 5).
///
/// Returns `null` if valid.
String? validateAddress(String? value, {int minLength = 5}) {
  final trimmed = value?.trim() ?? '';

  if (trimmed.isEmpty) return 'Address is required';

  if (trimmed.length < minLength) {
    return 'Please enter a more complete address';
  }

  return null;
}
