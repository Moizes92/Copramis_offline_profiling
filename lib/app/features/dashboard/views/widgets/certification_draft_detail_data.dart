import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_media_viewer.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_reference_names.dart';

class CertificationDraftDetailData {
  const CertificationDraftDetailData._();

  static List<MapEntry<String, String>> producerRows(
    Map<String, dynamic> producer,
    CertificationDraftReferenceNames references,
  ) {
    final rows = rowsFor({
      'totalAreaAcres': producer['totalAreaAcres'],
      'belongsToAmcos': producer['belongsToAmcos'],
    });
    final amcosId = producer['primaryAmcosId']?.toString();
    if (producer['belongsToAmcos'] == true && hasValue(amcosId)) {
      rows.add(MapEntry('Primary AMCOS', references.amcosName(amcosId!)));
    }
    final farms = producer['farms'] as List? ?? const [];
    for (var index = 0; index < farms.length; index++) {
      final farm = map(farms[index]);
      final prefix = 'Farm ${index + 1}';
      if (hasValue(farm['farmName'])) {
        rows.add(MapEntry('$prefix · Name', '${farm['farmName']}'));
      }
      rows.add(MapEntry('$prefix · Location', 'Captured'));
      rows.addAll(
        rowsFor({
          'areaValue': farm['areaValue'],
          'areaUnit': farm['areaUnit'],
          'cultivatedAreaValue': farm['cultivatedAreaValue'],
          'landTenureCode': farm['landTenureCode'],
          'landTenureOther': farm['landTenureOther'],
          'farmingPractice': farm['farmingPractice'],
        }, prefix: prefix),
      );
      final crops = (farm['crops'] as List? ?? const [])
          .whereType<Map>()
          .map((crop) => crop['cropId']?.toString())
          .whereType<String>()
          .map(references.crop)
          .toList();
      if (crops.isNotEmpty) {
        rows.add(MapEntry('$prefix · Crops', crops.join(', ')));
      }
    }
    return rows;
  }

  static List<MapEntry<String, String>> warehouseRows(
    Map<String, dynamic> warehouse,
    CertificationDraftReferenceNames references,
  ) {
    final rows = <MapEntry<String, String>>[];
    final warehouses = warehouse['rows'] as List? ?? const [];
    for (var index = 0; index < warehouses.length; index++) {
      final item = map(warehouses[index]);
      final prefix = 'Warehouse ${index + 1}';
      rows.addAll(
        rowsFor({
          'warehouseName': item['warehouseName'],
          'physicalAddress': item['physicalAddress'],
          'locationSnapshot': item['locationSnapshot'],
          'latitude': item['latitude'],
          'longitude': item['longitude'],
          'capacityMt': item['capacityMt'],
          'ownershipType': item['ownershipType'],
          'registeredWithOtherAuthority': item['registeredWithOtherAuthority'],
        }, prefix: prefix),
      );
      final wardId = item['wardId']?.toString();
      if (hasValue(wardId)) {
        rows.add(MapEntry('$prefix · Ward', references.wardName(wardId!)));
      }
      final activityId = item['warehouseDomainActivityId']?.toString();
      if (hasValue(activityId)) {
        rows.add(
          MapEntry(
            '$prefix · Warehouse activity',
            references.warehouseActivityName(activityId!),
          ),
        );
      }
    }
    return rows;
  }

  static List<CertificationDraftMedia> media(
    Map<String, dynamic> party,
    Map<String, dynamic> producer,
    dynamic attributes,
  ) => [
    if (map(producer['picture']).isNotEmpty)
      _file('Farmer photo', map(producer['picture'])),
    for (final raw
        in (party['documents'] as List? ?? const []).whereType<Map>())
      _file(label(raw['documentCode'] ?? 'Attachment'), raw),
    for (final raw in (attributes as List? ?? const []).whereType<Map>())
      if (hasValue(raw['documentBase64']))
        _file(label(raw['fieldCode'] ?? 'Attachment'), raw),
  ].whereType<CertificationDraftMedia>().toList();

  static CertificationDraftMedia? _file(String label, Map raw) {
    final base64 = '${raw['documentBase64'] ?? raw['fileContentBase64'] ?? ''}';
    if (base64.isEmpty) return null;
    return CertificationDraftMedia(
      label: label,
      fileName: '${raw['documentName'] ?? raw['fileName'] ?? 'Attachment'}',
      mimeType: '${raw['documentMimeType'] ?? raw['contentType'] ?? ''}',
      base64: base64,
    );
  }

  static List<MapEntry<String, String>> rowsFor(
    Map source, {
    String prefix = '',
  }) {
    final rows = <MapEntry<String, String>>[];
    source.forEach((rawKey, value) {
      final key = '$rawKey';
      if (!hasValue(value) || _hidden(key.toLowerCase())) return;
      final rowLabel = prefix.isEmpty ? label(key) : '$prefix · ${label(key)}';
      if (value is Map) {
        rows.addAll(rowsFor(value, prefix: rowLabel));
      } else if (value is List) {
        for (final item in value) {
          if (item is! Map && hasValue(item)) {
            rows.add(MapEntry(rowLabel, '$item'));
          }
        }
      } else {
        rows.add(MapEntry(rowLabel, display(value)));
      }
    });
    return rows;
  }

  static String name(Map party, Map account) {
    final legalName = party['legalName']?.toString().trim();
    if (legalName?.isNotEmpty == true) return legalName!;
    final name = [
      account['firstName'],
      account['lastName'],
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' ');
    return name.isEmpty ? 'New application' : name;
  }

  static String registrationType(Map draft) =>
      draft['registration_type'] == 'WAREHOUSE_OWNER'
      ? 'Warehouse owner'
      : 'Producer';
  static Map<String, dynamic> map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};
  static bool hasValue(dynamic value) =>
      value != null && '$value'.trim().isNotEmpty;
  static String display(dynamic value) => '$value'.replaceAll('_', ' ');
  static String label(dynamic value) => '$value'
      .replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceAll('_', ' ')
      .replaceFirstMapped(RegExp(r'^.'), (match) => match[0]!.toUpperCase());

  static bool _hidden(String key) =>
      key.endsWith('id') ||
      key.contains('base64') ||
      key.contains('boundary') ||
      key == 'location' ||
      key == 'changeaction' ||
      key == 'includeinregistration' ||
      key.contains('documentname') ||
      key.contains('mimetype') ||
      key.contains('contenttype');
}
