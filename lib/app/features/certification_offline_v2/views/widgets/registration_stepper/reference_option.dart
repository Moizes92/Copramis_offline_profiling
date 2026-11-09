class RegistrationReferenceOption {
  const RegistrationReferenceOption({
    required this.id,
    required this.label,
    this.wardId,
  });

  final String id;
  final String label;
  final String? wardId;
}
