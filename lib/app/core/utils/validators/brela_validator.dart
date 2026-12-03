/// Registry verification is performed during sync. No universal format is assumed.
String? validateBrela(String? value, {bool required = true}) {
  if ((value ?? '').trim().isEmpty) {
    return required ? 'BRELA number is required.' : null;
  }
  return null;
}
