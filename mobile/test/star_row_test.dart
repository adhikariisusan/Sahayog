// SahayogStarRow: a 5-star row with partial fill, used wherever a rating
// is actively being compared/decided on (see request_details_screen.dart's
// _ProviderStatsLine).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';

void main() {
  Future<void> pumpRow(WidgetTester tester, double rating) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SahayogStarRow(rating: rating))));
  }

  testWidgets('always renders a 5-star background regardless of the value', (tester) async {
    await pumpRow(tester, 3.4);

    // 5 background stars, plus a filled overlay only on stars with a
    // nonzero fraction — 3.4 fully fills stars 0-2 and partially fills
    // star 3; star 4's fraction is 0, so it gets no overlay at all.
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(9));
  });

  testWidgets('an out-of-range rating is clamped, not crashed on', (tester) async {
    await pumpRow(tester, 7.2);
    expect(tester.takeException(), isNull);

    await pumpRow(tester, -1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an optional label renders alongside the stars', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SahayogStarRow(rating: 4.6, label: '4.6 (12)'))),
    );

    expect(find.text('4.6 (12)'), findsOneWidget);
  });

  testWidgets('no label means no trailing text', (tester) async {
    await pumpRow(tester, 4.6);

    expect(find.byType(Text), findsNothing);
  });
}
