import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_sso_client/main.dart';

void main() {
  testWidgets('App renders login screen when logged out', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp(isLoggedIn: false));
    expect(find.text('Flutter SSO Client'), findsOneWidget);
  });
}
