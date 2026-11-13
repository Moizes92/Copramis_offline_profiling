import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';

class CertificationDraftReferenceNames {
  const CertificationDraftReferenceNames({
    this.operationName,
    this.crops = const {},
    this.amcos = const {},
  });

  final String? operationName;
  final Map<String, String> crops;
  final Map<String, String> amcos;

  String crop(String id) => crops[id] ?? 'Selected crop';
  String amcosName(String id) => amcos[id] ?? 'AMCOS member';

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
      ]);
      final operations = values[0] as List;
      final crops = _names(values[1], const ['crops']);
      final amcos = _names(values[2], const ['cooperatives', 'amcos']);
      final operation = operations.cast<dynamic>().where(
        (item) => item.id == operationId,
      );
      return CertificationDraftReferenceNames(
        operationName: operation.isEmpty ? null : operation.first.name,
        crops: crops,
        amcos: amcos,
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

  static String _id(Map value) =>
      '${value['id'] ?? value['code'] ?? value['fieldCode'] ?? ''}';
  static String _label(Map value) =>
      '${value['commonName'] ?? value['name'] ?? value['label'] ?? value['displayName'] ?? ''}';
}
