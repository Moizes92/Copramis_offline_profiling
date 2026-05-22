/// Email address validators
///
/// Usage:
///   validator: validateEmail,
///   validator: (v) => validateEmail(v, required: false),
library;

/// Validates an email address.
///
/// Returns `null` if valid.
/// Pass [required: false] for optional email fields (e.g. "Email (optional)").
String? validateEmail(String? value, {bool required = true}) {
  final trimmed = value?.trim() ?? '';

  if (trimmed.isEmpty) {
    return required ? 'Email address is required' : null;
  }

  // Standard email format: local@domain.tld
  final emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
  );

  if (!emailRegex.hasMatch(trimmed)) {
    return 'Enter a valid email address (e.g. name@example.com)';
  }

  return null;
}
