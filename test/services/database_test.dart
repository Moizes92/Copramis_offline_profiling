import 'package:flutter_test/flutter_test.dart';
import 'package:copramis_tool/app/core/services/id_generation_service.dart';
import 'package:copramis_tool/app/core/models/local/id_mapping_model.dart';
import 'package:copramis_tool/app/core/models/local/registration_session_model.dart';

/// Test suite for UUID generation and model functionality
void main() {
  group('UUID Generation Service Tests', () {
    test('generates valid UUID v4', () {
      final uuid = IdGenerationService.generateLocalId();
      expect(uuid, isNotEmpty);
      expect(uuid.length, equals(36)); // UUID format: 8-4-4-4-12
      expect(IdGenerationService.isValidUuid(uuid), isTrue);
    });

    test('generates unique UUIDs', () {
      final uuid1 = IdGenerationService.generateLocalId();
      final uuid2 = IdGenerationService.generateLocalId();
      expect(uuid1, isNot(equals(uuid2)));
    });

    test('validates UUID format correctly', () {
      expect(IdGenerationService.isValidUuid('invalid'), isFalse);
      expect(IdGenerationService.isValidUuid(''), isFalse);
      expect(IdGenerationService.isValidUuid(null), isFalse);

      final validUuid = IdGenerationService.generateLocalId();
      expect(IdGenerationService.isValidUuid(validUuid), isTrue);
    });
  });

  group('ID Mapping Model Tests', () {
    test('creates mapping for insert with required fields', () {
      final localId = IdGenerationService.generateLocalId();
      final mapping = IdMappingModel.forInsert(
        localId: localId,
        entityType: EntityType.registration,
        entityLocalPk: 1,
      );

      expect(mapping.localId, equals(localId));
      expect(mapping.entityType, equals(EntityType.registration));
      expect(mapping.entityLocalPk, equals(1));
      expect(mapping.syncStatus, equals('PENDING'));
      expect(mapping.serverId, isNull);
      expect(mapping.createdAt, isNotNull);
    });

    test('converts to and from database map correctly', () {
      final localId = IdGenerationService.generateLocalId();
      final original = IdMappingModel.forInsert(
        localId: localId,
        entityType: EntityType.farm,
        entityLocalPk: 5,
      );

      final dbMap = IdMappingModel.toDbMap(original);
      final restored = IdMappingModel.fromDbMap(dbMap);

      expect(restored.localId, equals(original.localId));
      expect(restored.entityType, equals(original.entityType));
      expect(restored.entityLocalPk, equals(original.entityLocalPk));
      expect(restored.syncStatus, equals(original.syncStatus));
    });
  });

  group('Registration Session Model Tests', () {
    test('creates new active session', () {
      final sessionId = IdGenerationService.generateSessionId();
      final session = RegistrationSessionModel.createNew(
        sessionId: sessionId,
        agentId: 'agent-123',
        certificateId: 'cert-456',
      );

      expect(session.sessionId, equals(sessionId));
      expect(session.agentId, equals('agent-123'));
      expect(session.certificateId, equals('cert-456'));
      expect(session.status, equals(SessionStatus.active));
      expect(session.totalRegistrations, equals(0));
      expect(session.syncedCount, equals(0));
      expect(session.startedAt, isNotNull);
      expect(session.completedAt, isNull);
    });

    test('converts to and from database map correctly', () {
      final sessionId = IdGenerationService.generateSessionId();
      final original = RegistrationSessionModel.createNew(
        sessionId: sessionId,
        agentId: 'agent-789',
      );

      final updated = original.copyWith(totalRegistrations: 5, syncedCount: 2);

      final dbMap = RegistrationSessionModel.toDbMap(updated);
      final restored = RegistrationSessionModel.fromDbMap(dbMap);

      expect(restored.sessionId, equals(updated.sessionId));
      expect(restored.agentId, equals(updated.agentId));
      expect(restored.totalRegistrations, equals(5));
      expect(restored.syncedCount, equals(2));
      expect(restored.status, equals(SessionStatus.active));
    });
  });

  group('Entity Type Constants Tests', () {
    test('entity types are correctly defined', () {
      expect(EntityType.registration, equals('REGISTRATION'));
      expect(EntityType.farm, equals('FARM'));
      expect(EntityType.document, equals('DOCUMENT'));
    });

    test('sync status values are correctly defined', () {
      expect(MappingSyncStatus.pending, equals('PENDING'));
      expect(MappingSyncStatus.mapped, equals('MAPPED'));
      expect(MappingSyncStatus.failed, equals('FAILED'));
    });

    test('session status values are correctly defined', () {
      expect(SessionStatus.active, equals('ACTIVE'));
      expect(SessionStatus.completed, equals('COMPLETED'));
      expect(SessionStatus.abandoned, equals('ABANDONED'));
    });
  });
}
