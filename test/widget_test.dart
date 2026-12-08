import 'package:flutter_test/flutter_test.dart';
import 'package:snake_ladder/main.dart';
import 'package:snake_ladder/splash.dart';

void main() {
  testWidgets('App starts with SplashScreen and displays branding',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    // Verify SplashScreen is loaded
    expect(find.byType(SplashScreen), findsOneWidget);

    // Verify Title and Tagline exist
    expect(find.text('SNAKE & LADDER'), findsOneWidget);
    expect(find.text('Roll • Climb • Conquer'), findsOneWidget);
    expect(find.text('ROYAL EDITION'), findsOneWidget);
  });
}
