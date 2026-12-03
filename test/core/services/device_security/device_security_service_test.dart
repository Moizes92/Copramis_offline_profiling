import 'package:copramis_tool/app/core/services/device_security/device_security_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('blocks when Developer Options is enabled', () {
    final assessment = DeviceSecurityAssessment.fromPlatformResult(const {
      'issues': ['developerOptions'],
    }, enforcementEnabled: true);

    expect(assessment.isBlocked, isTrue);
    expect(assessment.canOpenSecuritySettings, isTrue);
  });

  test('does not block when enforcement is disabled', () {
    final assessment = DeviceSecurityAssessment.fromPlatformResult(const {
      'issues': ['developerOptions'],
    }, enforcementEnabled: false);

    expect(assessment.isBlocked, isFalse);
  });

  for (final code in [
    'usbDebugging',
    'simulator',
    'compromisedDevice',
    'developmentBuild',
    'checkUnavailable',
    'unknownFutureCheck',
  ]) {
    test('does not block for $code without Developer Options', () {
      final assessment = DeviceSecurityAssessment.fromPlatformResult({
        'issues': [code],
      }, enforcementEnabled: true);

      expect(assessment.isBlocked, isFalse);
      expect(assessment.canOpenSecuritySettings, isFalse);
      expect(assessment.issues, isEmpty);
    });
  }

  test('blocks Developer Options even alongside legacy checks', () {
    final assessment = DeviceSecurityAssessment.fromPlatformResult(const {
      'issues': ['compromisedDevice', 'developerOptions', 'usbDebugging'],
    }, enforcementEnabled: true);

    expect(assessment.isBlocked, isTrue);
    expect(assessment.issues, [DeviceSecurityIssue.developerOptions]);
  });

  test('allows a device with Developer Options disabled', () {
    final assessment = DeviceSecurityAssessment.fromPlatformResult(const {
      'issues': [],
    }, enforcementEnabled: true);

    expect(assessment.isBlocked, isFalse);
  });

  test('does not block when the native check is unavailable', () {
    final assessment = DeviceSecurityAssessment.unavailable(
      enforcementEnabled: true,
    );

    expect(assessment.isBlocked, isFalse);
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
