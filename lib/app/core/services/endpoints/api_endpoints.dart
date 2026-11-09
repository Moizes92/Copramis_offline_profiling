import '../../config/environment_config.dart';

/// Central catalog for API endpoint paths and URL builders.
class ApiEndpoints {
  const ApiEndpoints._();

  static const authentication = AuthenticationEndpoints._();
  static const portal = PortalEndpoints._();
  static const backoffice = BackofficeEndpoints._();
  static const certification = CertificationEndpoints._();
  static const stockTraceability = StockTraceabilityEndpoints._();
}

class AuthenticationEndpoints {
  const AuthenticationEndpoints._();

  String get portalToken =>
      '${EnvironmentConfig.portalKeycloakUrl}/realms/${EnvironmentConfig.portalRealm}/protocol/openid-connect/token';

  String get backofficeToken =>
      '${EnvironmentConfig.backofficeKeycloakUrl}/realms/${EnvironmentConfig.backofficeRealm}/protocol/openid-connect/token';

  String get token =>
      EnvironmentConfig.isPortalRealm ? portalToken : backofficeToken;

  String get userInfo =>
      '${EnvironmentConfig.keycloakUrl}/realms/${EnvironmentConfig.realm}/protocol/openid-connect/userinfo';

  String get logout =>
      '${EnvironmentConfig.keycloakUrl}/realms/${EnvironmentConfig.realm}/protocol/openid-connect/logout';
}

class PortalEndpoints {
  const PortalEndpoints._();

  String get certificationOfflineSyncBase =>
      '${EnvironmentConfig.baseUrl}/certification/portal/api/v1/offline/sync';

  String get certificationOfflineUploadBase =>
      '${EnvironmentConfig.baseUrl}/certification/portal/api/v1/offline/upload';

  String get certificationOfflineV2Base =>
      '${EnvironmentConfig.certificationBaseUrl}/certification/portal/api/v2/offline';
}

class BackofficeEndpoints {
  const BackofficeEndpoints._();

  String get certificationOfflineBase =>
      '${EnvironmentConfig.baseUrl}/certification/backoffice/api/v1/offline';

  String get certificationOfflineSyncBase => '$certificationOfflineBase/sync';

  String get certificationOfflineUploadBase =>
      '$certificationOfflineBase/upload';

  String get certificationOfflineV2Base =>
      '${EnvironmentConfig.certificationBaseUrl}/certification/backoffice/api/v2/offline';

  String get stockTraceabilityBase =>
      '${EnvironmentConfig.baseUrl}/traceability/backoffice/api/v1';
}

class CertificationEndpoints {
  const CertificationEndpoints._();

  bool get _isPortal => EnvironmentConfig.isPortalRealm;

  String get syncBase => _isPortal
      ? ApiEndpoints.portal.certificationOfflineSyncBase
      : ApiEndpoints.backoffice.certificationOfflineBase;

  String get uploadBase => _isPortal
      ? ApiEndpoints.portal.certificationOfflineUploadBase
      : ApiEndpoints.backoffice.certificationOfflineUploadBase;

  /// Eligibility has the same response contract in both realms; only the
  /// endpoint family differs.
  String get eligibilityBase => _isPortal
      ? ApiEndpoints.portal.certificationOfflineSyncBase
      : ApiEndpoints.backoffice.certificationOfflineSyncBase;

  String agentInfo(String userId) => '$eligibilityBase/agent/$userId';

  String portalSyncStatus(String certificateId) =>
      '${ApiEndpoints.portal.certificationOfflineSyncBase}/status/$certificateId';

  String locations({String? certificateId}) => _syncUrl(
    portalPath: '/locations',
    backofficePath: '/sync/locations',
    certificateId: certificateId,
  );

  String serviceFields({String? certificateId}) => _syncUrl(
    portalPath: '/service',
    backofficePath: '/sync/service',
    certificateId: certificateId,
  );

  String requiredDocuments({String? certificateId}) => _syncUrl(
    portalPath: '/required-documents',
    backofficePath: '/sync/required-documents',
    certificateId: certificateId,
  );

  String crops({String? certificateId}) => _syncUrl(
    portalPath: '/crops',
    backofficePath: '/sync/crops',
    certificateId: certificateId,
  );

  String uploadApplications({String? agentId}) {
    if (!_isPortal) return '$uploadBase/applications';
    if (agentId == null || agentId.isEmpty) {
      throw const EndpointException('Agent is required for portal upload');
    }
    return '$uploadBase/applications/$agentId';
  }

  String uploadSessionStatus({required String sessionId, String? agentId}) {
    if (!_isPortal) return '$uploadBase/session-status/$sessionId';
    if (agentId == null || agentId.isEmpty) {
      throw const EndpointException(
        'Agent is required for portal status check',
      );
    }
    return '$uploadBase/session-status/$sessionId/$agentId';
  }

  String _syncUrl({
    required String portalPath,
    required String backofficePath,
    String? certificateId,
  }) {
    if (!_isPortal) return '$syncBase$backofficePath';
    if (certificateId == null || certificateId.isEmpty) {
      throw const EndpointException(
        'Agent certificate is required for portal sync',
      );
    }
    return Uri.parse(
      '$syncBase$portalPath',
    ).replace(queryParameters: {'certificateId': certificateId}).toString();
  }
}

class StockTraceabilityEndpoints {
  const StockTraceabilityEndpoints._();

  /// Returns the base URL for stock traceability endpoints, depending on the environment.
  String get backofficeBase => ApiEndpoints.backoffice.stockTraceabilityBase;

  String get eventOfflineConfig => '$backofficeBase/event-types/offline-config';

  String get bbtGrowers => '$backofficeBase/growers/bbt-sync';

  String get cropEvents => '$backofficeBase/offline-sync/crop-events';

  String get schedules => '$backofficeBase/traceability-schedules';

  String get locations => '$backofficeBase/locations';
}

class EndpointException implements Exception {
  const EndpointException(this.message);

  final String message;

  @override
  String toString() => message;
}
