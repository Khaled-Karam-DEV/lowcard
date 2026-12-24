// The moment the card comes up, every third frame.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'kit.dart';

void main() => testWidgets('moment', (t) async {
  final shop = (await start(t)).shop!;
  expect(shop.parts, isNotEmpty);
  await t.tap(find.byKey(const ValueKey('slot-pads')));
  await settle(t);
  await t.tap(find.text('Take one'));
  for (var i = 0; i < 24; i++) {
    for (var k = 0; k < 3; k++) {
      await t.pump(frame);
    }
    await save(t, '../lowcard-studio/moment/${i.toString().padLeft(2, '0')}.png');
  }
});
