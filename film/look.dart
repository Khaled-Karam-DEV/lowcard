import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'kit.dart';

const out = '../lowcard-studio/shots';
void main() {
  testWidgets('pages', (t) async {
    await start(t);
    await save(t, '$out/1.png', ratio: 1.5);
    await t.tap(find.byKey(const ValueKey('slot-tube')));
    await settle(t);
    await save(t, '$out/2.png', ratio: 1.5);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.text('Take one'));
      await t.pump(const Duration(milliseconds: 260));
      if (i == 0) await save(t, '$out/3.png', ratio: 1.5);
    }
    await settle(t);
    await save(t, '$out/4.png', ratio: 1.5);
    await t.tap(find.text('Send the card'));
    await settle(t);
    await t.tap(find.text('They’re here'));
    await settle(t, 100);
    await save(t, '$out/5.png', ratio: 1.5);
    await t.tap(find.text('Put them on the shelf'));
    await t.pump();
    await settle(t, 650);
    await save(t, '$out/6.png', ratio: 1.5);
    await settle(t, 2500);
    await save(t, '$out/7.png', ratio: 1.5);
    await t.tap(find.text('Shelves'));
    await settle(t);
    await t.tap(find.textContaining('Cards'));
    await settle(t, 300);
    await save(t, '$out/8.png', ratio: 1.5);
    await t.tap(find.text('Who took what'));
    await settle(t, 300);
    await save(t, '$out/9.png', ratio: 1.5);
  });
}
