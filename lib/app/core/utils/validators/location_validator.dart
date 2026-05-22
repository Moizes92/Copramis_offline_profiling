/// Location (Ward / Village) validators
///
/// Usage:
///   validateWard(_selectedWardId)
///   validateVillage(_selectedVillageId)
library;

/// Validates that a ward has been selected.
String? validateWard(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Please select a ward';
  }
  return null;
}

/// Validates that a village has been selected.
String? validateVillage(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Please select a village';
  }
  return null;
}
