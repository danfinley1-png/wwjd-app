import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wwjd_app/models/gift_activity.dart';
import 'package:wwjd_app/widgets/gift_week_card.dart';

void main() {
  final rosary = GiftActivity(
    id: 'rosary',
    title: 'Rosary',
    description: 'Pray the Rosary',
    frequency: 'Daily',
    specificTime: '07:00',
    hasReminder: true,
  );
  final thursday = DateTime(2026, 12, 3);

  Future<void> pumpAt(WidgetTester tester, double width) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: GiftWeekCard(
                gift: rosary,
                now: thursday,
                loadProfileFromStorage: false,
                onComplete: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('daily gift week card at phone width', (tester) async {
    await pumpAt(tester, 360);
    expect(find.text('Rosary'), findsOneWidget);
    expect(find.text('Thursday, Dec 3'), findsOneWidget);
    expect(find.text('This week · Nov 30–Dec 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('daily gift week card at desktop width', (tester) async {
    await pumpAt(tester, 1100);
    expect(find.text('Thursday, Dec 3'), findsOneWidget);
    expect(find.text('This week · Nov 30–Dec 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail week strip uses the same date and week', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GiftWeekStrip(gift: rosary, now: thursday),
        ),
      ),
    );
    expect(find.text('Thursday, Dec 3'), findsOneWidget);
    expect(find.text('This week · Nov 30–Dec 6'), findsOneWidget);
  });
}
