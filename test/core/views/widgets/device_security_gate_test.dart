import 'package:copramis_tool/app/core/services/device_security/device_security_service.dart';
import 'package:copramis_tool/app/core/views/widgets/device_security_gate.dart';
import 'package:copramis_tool/app/shared/widgets/buttons/shared_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildPage(DeviceSecurityAssessment assessment) {
    return MaterialApp(
      home: DeviceSecurityBlockedPage(
        assessment: assessment,
        isChecking: false,
        onCheckAgain: () {},
        onOpenSecuritySettings: assessment.canOpenSecuritySettings
            ? () {}
            : null,
      ),
    );
  }

  testWidgets('shows the shared Android warning UI and actions', (
    tester,
  ) async {
    final assessment = DeviceSecurityAssessment.fromPlatformResult(const {
      'issues': ['developerOptions'],
    }, enforcementEnabled: true);

    await tester.pumpWidget(buildPage(assessment));

    expect(find.text('Developer options detected'), findsOneWidget);
    expect(
      find.text(
        'Turn off Developer options in your phone settings to continue.',
      ),
      findsOneWidget,
    );
    expect(find.text('Open settings'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    expect(find.text('Call us toll-free 0800 117 777'), findsOneWidget);
    expect(find.byType(SharedButton), findsNWidgets(2));
  });

  testWidgets('gate only blocks Developer Options and clears after retry', (
    tester,
  ) async {
    final checker = _FakeChecker();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceSecurityServiceProvider.overrideWithValue(checker),
          deviceSecurityStartupProvider.overrideWith(_CompletedStartup.new),
        ],
        child: const MaterialApp(
          home: DeviceSecurityGate(child: Scaffold(body: Text('App content'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('App content'), findsOneWidget);
    expect(find.text('Modified device detected'), findsNothing);

    checker.issueCodes = ['developerOptions'];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Developer options detected'), findsOneWidget);
    expect(find.text('App content'), findsNothing);

    checker.issueCodes = [];
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();

    expect(find.text('App content'), findsOneWidget);
    expect(find.text('Developer options detected'), findsNothing);
  });
}

class _CompletedStartup extends DeviceSecurityStartupNotifier {
  @override
  bool build() => true;
}

class _FakeChecker implements DeviceSecurityChecker {
  List<String> issueCodes = [
    'usbDebugging',
    'simulator',
    'compromisedDevice',
    'developmentBuild',
  ];

  @override
  bool get enforcementEnabled => true;

  @override
  Future<DeviceSecurityAssessment> assess() async =>
      DeviceSecurityAssessment.fromPlatformResult({
        'issues': issueCodes,
      }, enforcementEnabled: true);

  @override
  Future<bool> openSecuritySettings() async => true;
}
