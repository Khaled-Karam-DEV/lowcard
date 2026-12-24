// The app's own store and client against a real Supabase, with four phones.
//   flutter test supabase/tests/live.dart --dart-define SUPABASE_URL=... --dart-define SUPABASE_PUBLISHABLE_KEY=... --dart-define CODE=...
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lowcard/data/shop.dart';
import 'package:lowcard/data/store.dart';
import 'package:lowcard/data/supabase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const url = String.fromEnvironment('SUPABASE_URL'), key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'), code = String.fromEnvironment('CODE');
SupabaseBackend phone() => SupabaseBackend(SupabaseClient(url, key, authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit)));
Matcher refused(Why w) => throwsA(isA<Refused>().having((e) => e.why, 'why', w));

void main() {
  test('four phones, one shelf', () async {
    HttpOverrides.global = null;
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final phones = List.generate(4, (_) => phone()), a = phones[0], b = phones[1];
    expect(await a.load(), null);
    await expectLater(a.join('not-the-code'), refused(Why.notYours));
    for (final p in phones) {
      await p.join(code);
    }
    int qty(Shop? s, String id) => s!.part(id)!.qty;
    final first = await a.load();
    expect((first!.name, first.people.length, first.parts.length), ('Tarn Cycles', 3, 8));

    // The other phone hears about it.
    await Future<void>.delayed(const Duration(seconds: 3));
    final heard = b.changes.first.timeout(const Duration(seconds: 15));
    final take = Act(kind: Kind.take, part: 'tube', by: 'Edda');
    await a.send(take);
    await heard;
    await a.send(take); // the answer got lost, so it's sent again
    expect(qty(await b.load(), 'tube'), qty(first, 'tube') - 1);

    // Everyone reaches for the last ones at once.
    final n = qty(await a.load(), 'chain');
    final got = await Future.wait([for (var i = 0; i < n + 6; i++) phones[i % 4].send(Act(kind: Kind.take, part: 'chain', by: 'Milo')).then((_) => 1, onError: (Object e) => (e as Refused).why == Why.none ? 0 : throw e)]);
    expect(got.fold(0, (x, y) => x + y), n);
    expect(qty(await a.load(), 'chain'), 0);

    // Four people send the same card.
    final cards = await Future.wait([for (final p in phones) p.send(Act(kind: Kind.send, part: 'chain', by: 'Priya', n: 6)).then((_) => 1, onError: (Object e) => (e as Refused).why == Why.sent ? 0 : throw e)]);
    expect(cards.fold(0, (x, y) => x + y), 1);
    final o = (await b.load())!.away('chain')!;
    await b.send(Act(kind: Kind.arrive, part: 'chain', by: 'Milo', n: 6, of: o.id));
    await expectLater(a.send(Act(kind: Kind.arrive, part: 'chain', by: 'Edda', n: 6, of: o.id)), refused(Why.gone));
    expect(qty(await a.load(), 'chain'), 6);

    // The whole store on top: what it shows is what the database says.
    final store = Store(phones[2], await SharedPreferences.getInstance());
    await Future<void>.delayed(const Duration(seconds: 1));
    store.setMe('Edda');
    store.act(Act(kind: Kind.take, part: 'tape', by: 'Edda'));
    expect(qty(store.shop, 'tape'), qty(first, 'tape') - 1);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(store.waiting, 0);
    expect(qty(await b.load(), 'tape'), qty(first, 'tape') - 1);
    store.dispose();
  }, timeout: const Timeout(Duration(seconds: 90)));
}
