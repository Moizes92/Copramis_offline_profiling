/// Profile data state model for grower registration
///
/// Uses location IDs instead of names for proper hierarchical data integrity.
/// The village ID serves as a foreign key to the locations table, enabling
/// automatic resolution of the full location hierarchy.
class ProfileData {
  final String firstName;
  final String lastName;
  final String phoneNumber;
  final String idNumber;
  final String email;
  final String address;
  final String businessName;
  final String tinNumber; // Required for COMPANY applicant type
  final String? villageId; // Foreign key to locations.server_id
  final String? wardId; // Retained for UI restoration only
  final String? applicantType; // e.g. INDIVIDUAL / COMPANY

  const ProfileData({
    this.firstName = '',
    this.lastName = '',
    this.phoneNumber = '',
    this.idNumber = '',
    this.email = '',
    this.address = '',
    this.businessName = '',
    this.tinNumber = '',
    this.villageId,
    this.wardId,
    this.applicantType,
  });

  ProfileData copyWith({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? idNumber,
    String? email,
    String? address,
    String? businessName,
    String? tinNumber,
    String? villageId,
    String? wardId,
    String? applicantType,
    // Explicit nullability flags for clearing optional fields
    bool clearVillageId = false,
    bool clearWardId = false,
    bool clearApplicantType = false,
  }) {
    return ProfileData(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      idNumber: idNumber ?? this.idNumber,
      email: email ?? this.email,
      address: address ?? this.address,
      businessName: businessName ?? this.businessName,
      tinNumber: tinNumber ?? this.tinNumber,
      villageId: clearVillageId ? null : (villageId ?? this.villageId),
      wardId: clearWardId ? null : (wardId ?? this.wardId),
      applicantType: clearApplicantType
          ? null
          : (applicantType ?? this.applicantType),
    );
  }

  /// Validates required fields
  /// Note: idNumber, email, and address are optional
  bool get isValid =>
      firstName.isNotEmpty &&
      lastName.isNotEmpty &&
      phoneNumber.isNotEmpty &&
      villageId != null &&
      villageId!.isNotEmpty;

  /// Normalises a local phone number to international format (0XXXXXXXXX → 255XXXXXXXXX)
  static String _normalisePhone(String phone) {
    final trimmed = phone.trim();
    if (trimmed.startsWith('0') && trimmed.length >= 10) {
      return '255${trimmed.substring(1)}';
    }
    return trimmed;
  }

  /// Converts to database map for insertion
  Map<String, dynamic> toDbMap() {
    return {
      'applicant_type': applicantType ?? 'INDIVIDUAL',
      'first_name': firstName,
      'last_name': lastName,
      'phone_number': _normalisePhone(phoneNumber),
      'id_number': idNumber.isNotEmpty ? idNumber : null,
      'email': email.isNotEmpty ? email : null,
      'address': address.isNotEmpty ? address : null,
      'business_name': businessName.isNotEmpty ? businessName : null,
      'tin_number': tinNumber.isNotEmpty ? tinNumber : null,
      'village_id': villageId,
    };
  }
}
