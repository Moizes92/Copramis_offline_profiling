/// Tanzania mobile phone validation for local 06/07 numbers.
library;

/// Validates a Tanzanian mobile phone number.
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
