import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snake_ladder/daily_challenge_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('DailyChallengeScreen loads without LateInitializationError and without cup letters',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DailyChallengeScreen(username: 'TestUser'),
      ),
    );

    // Initial pump
    await tester.pump();

    // Verify title and streak widgets load properly
    expect(find.text('FIND THE LUCKY DICE'), findsOneWidget);
    expect(find.text('CURRENT STREAK'), findsOneWidget);

    // Verify "EMPTY CUP!" is NOT shown initially
    expect(find.text('❌ EMPTY CUP!'), findsNothing);

    // Verify NO cup alphabet labels (A, B, C, D) or "Cup 1/2/3" are displayed
    expect(find.text('Cup A'), findsNothing);
    expect(find.text('Cup B'), findsNothing);
    expect(find.text('Cup C'), findsNothing);
    expect(find.text('Cup 1'), findsNothing);
    expect(find.text('Cup 2'), findsNothing);
    expect(find.text('Cup 3'), findsNothing);

    // Verify preview status message is shown cleanly
    expect(find.text('👀 MEMORIZE THE DICE!'), findsOneWidget);

    // Dispose widget to verify clean timer cancellation
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('DailyChallengeScreen loads cleanly when already completed today without errors',
      (WidgetTester tester) async {
    final now = DateTime.now();
    final todayStr =
        "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";

    SharedPreferences.setMockInitialValues({
      'daily_last_played_date': todayStr,
      'daily_today_won': true,
      'daily_streak': 3,
      'daily_best_streak': 5,
      'daily_total_score': 350,
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: DailyChallengeScreen(username: 'TestUser'),
      ),
    );

    // Pump to process SharedPreferences init
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify no LateInitializationError occurred and title displays completed status
    expect(find.text('FIND THE LUCKY DICE'), findsOneWidget);
    expect(find.text('⭐ TODAY\'S CHALLENGE COMPLETED!'), findsOneWidget);
    expect(find.text('❌ EMPTY CUP!'), findsNothing);

    // Verify practice button is available
    expect(find.text('START PRACTICE'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
