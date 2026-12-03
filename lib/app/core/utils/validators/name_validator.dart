/// Personal name validators
///
/// Suitable for first name, last name, middle name, etc.
/// Allows letters (including accented), spaces, hyphens and apostrophes
/// to cover names like "O'Brien", "de la Cruz", "José".
///
/// Usage:
///   validator: validateName,
///   validator: (v) => validateName(v, label: 'Last Name'),
library;

/// Validates a personal name.
///
/// [label] is used in error messages (defaults to 'Name').
/// [minLength] minimum allowed character count (default 2).
/// [maxLength] maximum allowed character count (default 100).
///
/// Returns `null` if valid.
String? validateName(
  String? value, {
  String label = 'Name',
  int minLength = 2,
  int maxLength = 100,
  bool required = true,
}) {
  final trimmed = value?.trim() ?? '';

  if (trimmed.isEmpty) return required ? '$label is required' : null;

  if (trimmed.length < minLength) {
    return '$label must be at least $minLength characters';
  }

  if (trimmed.length > maxLength) {
    return '$label must not exceed $maxLength characters';
  }

  // Unicode letter block covers accented / non-ASCII letters.
  // Allows letters, spaces, hyphens and apostrophes.
  final nameRegex = RegExp(r"^[\p{L}\p{M} '\-’]+$", unicode: true);
  if (!nameRegex.hasMatch(trimmed) ||
      !RegExp(r'\p{L}', unicode: true).hasMatch(trimmed)) {
    return '$label must use letters, spaces, apostrophes or hyphens';
  }

  return null;
}
