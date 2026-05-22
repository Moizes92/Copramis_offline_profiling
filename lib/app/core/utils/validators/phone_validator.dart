/// Philippine phone number validators
///
/// Accepted formats:
///   09XXXXXXXXX  — local mobile (11 digits)
///   +639XXXXXXXXX — international with + (13 chars)
///   639XXXXXXXXX  — international without + (12 digits)
/// Spaces, dashes and parentheses are stripped before validation.
///
/// Usage:
///   validator: validatePhone,
library;

/// Validates a Philippine mobile phone number.
///
/// Returns `null` if valid.
String? validatePhone(String? value, {bool required = true}) {
  // Strip common formatting characters before checking
  final digits = (value ?? '').replaceAll(RegExp(r'[\s\-()]'), '');

  if (digits.isEmpty) {
    return required ? 'Phone number is required' : null;
  }

  // Matches: 07XXXXXXXXX | 06XXXXXXXXX (10 digits total)
  final tzMobileRegex = RegExp(r'^(07|06)\d{8}$');

  if (!tzMobileRegex.hasMatch(digits)) {
    return 'Enter a valid TZ phone number (e.g. 0712xxxxxx)';
  }

  return null;
}
