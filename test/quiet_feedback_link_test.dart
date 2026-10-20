import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wwjd_app/widgets/quiet_feedback_link.dart';

void main() {
  testWidgets('Feedback link stays one line on an iPhone-sized screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 700),
          ),
          child: Scaffold(
            appBar: AppBar(title: Text('Sharing My Gifts')),
            bottomNavigationBar: QuietFeedbackLink(
              screenName: 'Sharing My Gifts',
            ),
            body: Text('GIFT LIST'),
          ),
        ),
      ),
    );

    expect(find.text('GIFT LIST'), findsOneWidget);
    final link = tester.getRect(find.byType(QuietFeedbackLink));
    expect(link.height, lessThan(50));
    expect(link.top, greaterThan(700));
  });
}
