import 'package:flutter/services.dart';

/// Tanzania mobile-phone helpers for the certification v2 workflow only.
///
/// Agents enter a familiar local mobile number (06XXXXXXXX or 07XXXXXXXX),
/// while local drafts and upload payloads retain the canonical 255 format.
class CertificationV2Phone {
  CertificationV2Phone._();

  static final inputFormatters = <TextInputFormatter>[
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(10),
  ];

  static final _localMobile = RegExp(r'^(?:06|07)\d{8}$');
  static final _canonicalMobile = RegExp(r'^255(?:6|7)\d{8}$');

  static bool isBlank(String? value) =>
      _digits(value).isEmpty || _digits(value) == '0';

  static bool hasValue(String? value) => !isBlank(value);

  static String? validate(String? value, {bool required = true}) {
    final phone = localDisplay(value);
    if (isBlank(phone)) {
      return required ? 'Phone number is required.' : null;
    }
    if (!_localMobile.hasMatch(phone)) {
      return 'Enter a 10-digit Tanzanian mobile number starting with 06 or 07.';
    }
    return null;
  }

  /// Converts 06XXXXXXXX / 07XXXXXXXX to 2556XXXXXXXX / 2557XXXXXXXX.
  /// Invalid values are left untouched so validation remains responsible for
  /// preventing them from reaching a final submission.
  static String canonical(String? value) {
    final phone = _digits(value);
    if (_localMobile.hasMatch(phone)) return '255${phone.substring(1)}';
    return phone;
  }

  /// Converts canonical stored values back to the local editing format.
  static String localDisplay(String? value) {
    final phone = _digits(value);
    if (_canonicalMobile.hasMatch(phone)) return '0${phone.substring(3)}';
    return phone;
  }

  static String _digits(String? value) =>
      (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
}
