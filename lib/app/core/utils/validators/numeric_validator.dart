/// Numeric field validators
///
/// Covers farm size, cultivated area, number of trees, and any other
/// quantity / measurement inputs.
///
/// Usage:
///   // Farm size (decimal, must be > 0)
///   validator: validateNumeric,
///
///   // Tree count (whole number, must be > 0)
///   validator: (v) => validateNumeric(v, label: 'Coconut Trees', allowDecimal: false),
///
///   // Optional numeric field
///   validator: (v) => validateNumeric(v, required: false),
library;

/// Validates a numeric text input.
///
/// [label]        — used in error messages (defaults to 'Value').
/// [required]     — when false, an empty value is accepted (defaults to true).
/// [allowDecimal] — when false, only whole numbers are accepted (defaults to true).
/// [min]          — if provided, value must be ≥ min.
/// [max]          — if provided, value must be ≤ max.
///
/// Returns `null` if valid.
String? validateNumeric(
  String? value, {
  String label = 'Value',
  bool required = true,
  bool allowDecimal = true,
  double? min,
  double? max,
  bool positive = false,
}) {
  final trimmed = value?.trim() ?? '';

  if (trimmed.isEmpty) {
    return required ? '$label is required' : null;
  }

  final parsed = double.tryParse(trimmed);
  if (parsed == null || !parsed.isFinite) {
    return '$label must be a valid number';
  }

  if (positive && parsed <= 0) return '$label must be greater than zero';

  if (!allowDecimal && parsed != parsed.truncateToDouble()) {
    return '$label must be a whole number (no decimals)';
  }

  if (min != null && parsed < min) {
    final minDisplay = min == min.truncateToDouble()
        ? min.toInt().toString()
        : min.toString();
    return '$label must be at least $minDisplay';
  }

  if (max != null && parsed > max) {
    final maxDisplay = max == max.truncateToDouble()
        ? max.toInt().toString()
        : max.toString();
    return '$label must not exceed $maxDisplay';
  }

  return null;
}
