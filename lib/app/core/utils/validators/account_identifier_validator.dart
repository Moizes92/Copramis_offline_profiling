import 'email_validator.dart';

String? validateAccountIdentifier(String? value, {bool? isEmail}) {
  final text = (value ?? '').trim();
  if (text.isEmpty) {
    return isEmail == true
        ? 'Account email is required.'
        : isEmail == false
        ? 'Account phone number is required.'
        : 'Enter the account phone number or email.';
  }
  if (isEmail == true || (isEmail == null && text.contains('@'))) {
    return validateEmail(text);
  }
  final phone = text.replaceAll(RegExp(r'[\s()-]'), '');
  return RegExp(r'^\+?255[67]\d{8}$').hasMatch(phone)
      ? null
      : isEmail == false
      ? 'Enter a mobile number starting with 255 followed by 9 digits.'
      : 'Enter 255 followed by 9 mobile-number digits, or a valid email.';
}

String canonicalAccountIdentifier(String value) {
  final text = value.trim();
  if (text.contains('@')) return text;
  return text.replaceAll(RegExp(r'[\s()+-]'), '');
}
