/// Username / agent-login validators
///
/// Usage:
///   validator: validateUsername,
library;

/// Validates an agent username.
///
/// [minLength] — minimum allowed length (defaults to 3).
/// [maxLength] — maximum allowed length (defaults to 50).
///
/// Returns `null` if valid.
String? validateUsername(
  String? value, {
  int minLength = 3,
  int maxLength = 50,
}) {
  final trimmed = value?.trim() ?? '';

  if (trimmed.isEmpty) return 'Username is required';

  if (trimmed.length < minLength) {
    return 'Username must be at least $minLength characters';
  }

  if (trimmed.length > maxLength) {
    return 'Username must not exceed $maxLength characters';
  }

  return null;
}
