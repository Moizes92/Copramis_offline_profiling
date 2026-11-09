class PartyDocumentRequirement {
  const PartyDocumentRequirement({
    required this.code,
    required this.name,
    required this.partyType,
    required this.required,
    this.description,
  });

  final String code;
  final String name;
  final String partyType;
  final bool required;
  final String? description;

  factory PartyDocumentRequirement.fromJson(Map<String, dynamic> json) =>
      PartyDocumentRequirement(
        code: '${json['requiredDocumentCode'] ?? json['code']}',
        name: '${json['name'] ?? json['requiredDocumentCode']}',
        partyType: '${json['partyType'] ?? 'INDIVIDUAL'}',
        required: json['required'] == true,
        description: json['description']?.toString(),
      );
}
