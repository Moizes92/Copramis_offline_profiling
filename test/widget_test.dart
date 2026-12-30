import 'package:copramis_tool/app/core/views/pages/splash_page.dart';
import 'package:copramis_tool/app/features/auth/views/pages/login_page.dart';
import 'package:copramis_tool/main.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Signed-out startup goes from splash to login', (tester) async {
    dotenv.testLoad(fileInput: 'ENVIRONMENT=development');
    addTearDown(dotenv.clean);
    FlutterSecureStorage.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: CopramIsProfilingApp()));
    expect(find.byType(SplashPage), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(SplashPage), findsNothing);
  });
}
