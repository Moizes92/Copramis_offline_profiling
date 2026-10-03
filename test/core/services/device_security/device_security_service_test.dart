import 'package:copramis_tool/app/core/services/device_security/device_security_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('blocks enforced unsafe devices', () {
    final assessment = DeviceSecurityAssessment.fromPlatformResult(const {
      'issues': ['developerOptions', 'usbDebugging'],
    }, enforcementEnabled: true);

    expect(assessment.isBlocked, isTrue);
    expect(assessment.canOpenSecuritySettings, isTrue);
  });

  test('does not block when enforcement is disabled', () {
    final assessment = DeviceSecurityAssessment.fromPlatformResult(const {
      'issues': ['simulator', 'developmentBuild'],
    }, enforcementEnabled: false);

    expect(assessment.isBlocked, isFalse);
  });

  test('fails closed when an enforced native check is unavailable', () {
    final assessment = DeviceSecurityAssessment.unavailable(
      enforcementEnabled: true,
    );

    expect(assessment.isBlocked, isTrue);
    expect(assessment.issues, [DeviceSecurityIssue.checkUnavailable]);
  });

  test('supports Android and iOS only', () {
    expect(
      DeviceSecurityService(
        platform: TargetPlatform.android,
        enforcementEnabled: true,
      ).enforcementEnabled,
      isTrue,
    );
    expect(
      DeviceSecurityService(
        platform: TargetPlatform.iOS,
        enforcementEnabled: true,
      ).enforcementEnabled,
      isTrue,
    );
    expect(
      DeviceSecurityService(
        platform: TargetPlatform.macOS,
        enforcementEnabled: true,
      ).enforcementEnabled,
      isFalse,
    );
  });
}
