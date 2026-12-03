String normalizeIdentifier(String value) =>
    value.trim().replaceAll(RegExp(r'[\s-]'), '');

String? validateNin(String? value, {bool required = true}) {
  final normalized = normalizeIdentifier(value ?? '');
  if (normalized.isEmpty) return required ? 'NIDA number is required.' : null;
  return RegExp(r'^\d{20}$').hasMatch(normalized)
      ? null
      : 'NIDA number must contain exactly 20 digits.';
}
