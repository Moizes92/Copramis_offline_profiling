/// Business name validator
///
/// Suitable for company names, cooperative names, farm/estate names, etc.
/// Requires more than 2 characters.
///
/// Usage:
///   validator: validateBusinessName,
///   validator: (v) => validateBusinessName(v, label: 'Company Name'),
library;

/// Validates a business name.
///
/// [label] is used in error messages (defaults to 'Business name').
/// [minLength] minimum allowed character count (default 3, i.e. more than 2).
/// [maxLength] maximum allowed character count (default 200).
///
/// Returns `null` if valid.
String? validateBusinessName(
  String? value, {
  String label = 'Business name',
  int minLength = 3,
  int maxLength = 200,
  bool required = true,
}) {
  final trimmed = value?.trim() ?? '';

  if (trimmed.isEmpty) return required ? '$label is required' : null;

  if (trimmed.length < minLength) {
    return '$label must be more than ${minLength - 1} characters';
  }

  if (trimmed.length > maxLength) {
    return '$label must not exceed $maxLength characters';
  }

  return null;
}
