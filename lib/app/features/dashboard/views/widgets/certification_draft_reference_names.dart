import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';

class CertificationDraftReferenceNames {
  const CertificationDraftReferenceNames({
    this.operationName,
    this.crops = const {},
    this.amcos = const {},
    this.wards = const {},
    this.warehouseActivities = const {},
  });

  final String? operationName;
  final Map<String, String> crops;
  final Map<String, String> amcos;
  final Map<String, String> wards;
  final Map<String, String> warehouseActivities;

  String crop(String id) => crops[id] ?? 'Selected crop';
  String amcosName(String id) => amcos[id] ?? 'AMCOS member';
  String wardName(String id) => wards[id] ?? 'Assigned ward';
  String warehouseActivityName(String id) =>
      warehouseActivities[id] ?? 'Selected activity';

  static Future<CertificationDraftReferenceNames> load(
    String? operationId,
  ) async {
    if (operationId == null || operationId.isEmpty) {
      return const CertificationDraftReferenceNames();
    }
    try {
      final local = CertificationV2LocalRepository();
      final values = await Future.wait([
        local.loadOperations(),
        local.loadReferenceData(operationId: operationId, kind: 'crops'),
        local.loadReferenceData(operationId: operationId, kind: 'amcos'),
        local.loadReferenceData(operationId: operationId, kind: 'locations'),
        local.loadReferenceData(
          operationId: operationId,
          kind: 'warehouse-activities',
        ),
      ]);
      final operations = values[0] as List;
      final crops = _names(values[1], const ['crops']);
      final amcos = _names(values[2], const ['cooperatives', 'amcos']);
      final wards = _names(values[3], const ['wards']);
      final warehouseActivities = _warehouseActivityNames(values[4]);
      final operation = operations.cast<dynamic>().where(
        (item) => item.id == operationId,
      );
      return CertificationDraftReferenceNames(
        operationName: operation.isEmpty ? null : operation.first.name,
        crops: crops,
        amcos: amcos,
        wards: wards,
        warehouseActivities: warehouseActivities,
      );
    } catch (_) {
      return const CertificationDraftReferenceNames();
    }
  }

  static Map<String, String> _names(dynamic payload, List<String> keys) {
    final rows = payload is List
        ? payload
        : payload is Map
        ? keys
              .map((key) => payload[key])
              .firstWhere((value) => value is List, orElse: () => const [])
        : const [];
    if (rows is! List) return const {};
    return {
      for (final raw in rows.whereType<Map>())
        if (_id(raw).isNotEmpty && _label(raw).isNotEmpty)
          _id(raw): _label(raw),
    };
  }

  static Map<String, String> _warehouseActivityNames(dynamic payload) {
    final domains = payload is List
        ? payload
        : payload is Map
        ? payload['content'] ?? payload['data'] ?? const []
        : const [];
    if (domains is! List) return const {};
    return {
      for (final domain in domains.whereType<Map>())
        for (final activity
            in (domain['activities'] as List? ?? const []).whereType<Map>())
          if (_id(activity).isNotEmpty)
            _id(
              activity,
            ): '${domain['domainName'] ?? 'Warehouse'} · ${activity['name'] ?? 'Activity'}',
    };
  }

  static String _id(Map value) =>
      '${value['id'] ?? value['code'] ?? value['fieldCode'] ?? ''}';
  static String _label(Map value) =>
      '${value['commonName'] ?? value['name'] ?? value['label'] ?? value['displayName'] ?? ''}';
}
