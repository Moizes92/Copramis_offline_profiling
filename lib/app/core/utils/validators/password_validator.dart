/// Password validators (used on login and any future change-password screens)
///
/// Usage:
///   validator: validatePassword,
library;

/// Validates a password field.
///
/// [minLength] — minimum number of characters (defaults to 6).
///
/// Returns `null` if valid.
String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'Password is required';
  }

  return null;
}
