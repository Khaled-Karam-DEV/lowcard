import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lowcard/data/demo.dart';
import 'package:lowcard/data/shop.dart';
import 'package:lowcard/ui/stack.dart';
import '../film/kit.dart';

void main() {
  Future<void> open(WidgetTester t, String id) async {
    await t.ensureVisible(find.byKey(ValueKey('slot-$id')));
    await t.pump();
    await t.tap(find.byKey(ValueKey('slot-$id')));
    await settle(t);
  }

  testWidgets('a new phone asks who is holding it', (t) async {
    final s = await start(t, me: null);
    await t.tap(find.text('Milo'));
    await settle(t);
    expect((s.me, find.text('Tarn Cycles').evaluate().length), ('Milo', 1));
  });
  testWidgets('from a full stack to an order and back', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'];
      return null;
    });
    final s = await start(t);
    await open(t, 'tube');
    expect(find.text('Send the card'), findsNothing);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.text('Take one'));
      await t.pump(const Duration(milliseconds: 30)); // much faster than the boxes move
    }
    await settle(t);
    expect(s.shop!.part('tube')!.qty, 3);
    await t.tap(find.text('Send the card'));
    await settle(t);
    expect(copied, 'Order from Tarn Cycles\n10 × Inner tube, 700×25\n£3.20 each, £32 in all');
    await t.tap(find.text('They’re here'));
    await settle(t, 200);
    await t.tap(find.bySemanticsLabel('One fewer'));
    await t.pump();
    await t.tap(find.text('Put them on the shelf'));
    await settle(t, 2500);
    expect((s.shop!.part('tube')!.qty, s.shop!.orders.first.came), (12, 9));
    expect(t.takeException(), null);
  });
  testWidgets('a double tap on Send sends one card', (t) async {
    final s = await start(t);
    await open(t, 'sealant');
    final at = t.getCenter(find.text('Send the card'));
    await t.tapAt(at);
    await t.tapAt(at);
    await settle(t);
    expect(s.shop!.orders.where((o) => o.part == 'sealant').length, 1);
  });
  testWidgets('swipe the top box away, or let it spring back', (t) async {
    final s = await start(t);
    await open(t, 'chain');
    final r = t.getRect(find.byType(BoxStack)), top = Offset(r.center.dx, r.bottom - 6 * 58);
    await t.dragFrom(top, const Offset(50, 0));
    await settle(t);
    expect(s.shop!.part('chain')!.qty, 6);
    await t.dragFrom(top, const Offset(170, 0));
    await settle(t);
    expect(s.shop!.part('chain')!.qty, 5);
  });
  testWidgets('taking the last one, then none', (t) async {
    final s = await start(t);
    await open(t, 'cable');
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Take one'), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 20));
    }
    await settle(t);
    expect(s.shop!.part('cable')!.qty, 0);
  });
  testWidgets('put it back, from the page and from the list', (t) async {
    final s = await start(t);
    await open(t, 'tube');
    await t.tap(find.text('Take one'));
    await settle(t);
    await t.tap(find.text('Put it back'));
    await settle(t);
    expect(s.shop!.part('tube')!.qty, 7);
    expect(find.text('Put it back'), findsNothing);
    await t.tap(find.text('Shelves'));
    await settle(t);
    await t.tap(find.text('Who took what'));
    await settle(t);
    await t.tap(find.text('Put back').first);
    await settle(t);
    expect(s.shop!.part('pads')!.qty, 5);
  });
  testWidgets('Back goes to the shelves before it leaves', (t) async {
    await start(t);
    await t.tap(find.text('Cards, 1'));
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byKey(const ValueKey('slot-tube')), findsOneWidget);
  });
  testWidgets('less motion: nothing flies, everything still happens', (t) async {
    final s = await start(t, still: true);
    await t.tap(find.byKey(const ValueKey('slot-pads')));
    await t.pump();
    await t.pump();
    await t.tap(find.text('Take one'));
    await t.pump();
    await t.pump();
    expect((s.shop!.part('pads')!.qty, t.hasRunningAnimations && find.byType(RedCard).evaluate().isEmpty), (3, false));
    expect(find.byType(RedCard), findsOneWidget);
  });
  testWidgets('an empty workshop says so', (t) async {
    await start(t, shop: const Shop(name: 'New place', people: ['Edda'], parts: [], orders: [], acts: []));
    expect(find.textContaining('The shelves are empty'), findsOneWidget);
    await t.tap(find.text('Cards'));
    await settle(t);
    expect(find.textContaining('still in their stacks'), findsOneWidget);
  });

  final hard = () {
    final d = demoShop();
    return Shop(name: 'The Very Long Named Bicycle and Tricycle Workshop', people: const ['Edda', 'Maximiliana-Konstantina'], orders: d.orders, acts: d.acts, parts: [
      const Part(id: 'tube', name: 'Extra long presta valve inner tube', size: '700×25 to 700×32', look: 'tube', qty: 12000, low: 3, lot: 5000, supplier: 'The Fenwick and Sons Rubber Company', price: 1234567),
      ...d.parts.skip(1),
      const Part(id: 'odd', name: 'Odd thing', size: '', look: 'no such look', qty: 0, low: 0, lot: 1, supplier: 'X', price: 0),
    ]);
  };
  for (final (size, text) in const [(Size(320, 568), 1.0), (Size(360, 740), 2.0), (Size(393, 852), 3.0), (Size(844, 390), 1.0), (Size(820, 1180), 1.3), (Size(1280, 800), 1.0)]) {
    testWidgets('nothing spills at ${size.width.toInt()}×${size.height.toInt()}, text ×$text', (t) async {
      await start(t, shop: hard(), size: size, text: text, top: 24);
      expect(t.takeException(), null);
      if (const bool.fromEnvironment('shots')) await save(t, '../lowcard-studio/hard/${size.width.toInt()}-0.png');
      for (final id in ['tube', 'cable', 'sealant', 'odd']) {
        await t.scrollUntilVisible(find.byKey(ValueKey('slot-$id')), 80, scrollable: find.byType(Scrollable).first);
        await settle(t, 100);
        await open(t, id);
        expect(t.takeException(), null, reason: id);
        if (const bool.fromEnvironment('shots')) await save(t, '../lowcard-studio/hard/${size.width.toInt()}-$id.png');
        if (id == 'cable') {
          await t.ensureVisible(find.text('They’re here'));
          await t.tap(find.text('They’re here'));
          await settle(t, 200);
          expect(t.takeException(), null, reason: 'counting');
        }
        await t.binding.handlePopRoute();
        await settle(t);
      }
      for (final tab in ['Cards', 'Who took what', 'Shelves']) {
        await t.tap(find.textContaining(tab).last);
        await settle(t, 200);
        expect(t.takeException(), null, reason: tab);
      }
    });
  }
}
