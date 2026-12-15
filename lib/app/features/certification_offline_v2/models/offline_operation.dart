enum OfflineRegistrationType { producer, warehouseOwner }

enum OfflineOperationType { agent, staff, bbt, combination }

class OfflineOperation {
  const OfflineOperation({
    required this.id,
    required this.code,
    required this.name,
    required this.registrationType,
    required this.operationType,
    required this.wardIds,
    required this.wardNames,
    required this.status,
    this.closesAt,
    this.isAvailable = true,
    this.lastVerifiedAt,
    this.pendingCorrectionCount = 0,
  });
  final String id;
  final String code;
  final String name;
  final OfflineRegistrationType registrationType;
  final OfflineOperationType operationType;
  final List<String> wardIds;
  final List<String> wardNames;
  final String status;
  final String? closesAt;
  final bool isAvailable;
  final String? lastVerifiedAt;
  final int pendingCorrectionCount;

  factory OfflineOperation.fromJson(Map<String, dynamic> json) =>
      OfflineOperation(
        id: json['id'] as String,
        code: json['code'] as String,
        name: json['name'] as String,
        registrationType: json['registrationType'] == 'WAREHOUSE_OWNER'
            ? OfflineRegistrationType.warehouseOwner
            : OfflineRegistrationType.producer,
        operationType: OfflineOperationType.values.firstWhere(
          (value) => value.name.toUpperCase() == json['operationType'],
          orElse: () => OfflineOperationType.agent,
        ),
        wardIds: List<String>.from(json['wardIds'] ?? const []),
        wardNames: List<String>.from(json['wardNames'] ?? const []),
        status: json['status'] as String? ?? 'ACTIVE',
        closesAt: json['closesAt'] as String?,
        isAvailable: json['isAvailable'] as bool? ?? true,
        lastVerifiedAt: json['lastVerifiedAt'] as String?,
        pendingCorrectionCount:
            (json['pendingCorrectionCount'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'registrationType':
        registrationType == OfflineRegistrationType.warehouseOwner
        ? 'WAREHOUSE_OWNER'
        : 'PRODUCER',
    'operationType': operationType.name.toUpperCase(),
    'wardIds': wardIds,
    'wardNames': wardNames,
    'status': status,
    'closesAt': closesAt,
    'isAvailable': isAvailable,
    'lastVerifiedAt': lastVerifiedAt,
    'pendingCorrectionCount': pendingCorrectionCount,
  };
}
