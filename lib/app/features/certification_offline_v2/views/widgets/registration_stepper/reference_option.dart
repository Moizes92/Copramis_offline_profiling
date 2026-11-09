class RegistrationReferenceOption {
  const RegistrationReferenceOption({
    required this.id,
    required this.label,
    this.wardId,
    this.data = const {},
  });

  final String id;
  final String label;
  final String? wardId;
  final Map<String, dynamic> data;
}
