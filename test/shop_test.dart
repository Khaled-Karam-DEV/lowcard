import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lowcard/data/demo.dart';
import 'package:lowcard/data/shop.dart';
import 'package:lowcard/data/store.dart';
import 'package:lowcard/data/supabase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;

/// A shop at the other end of a bad line.
class Line implements Backend {
  Shop s = demoShop();
  bool down = false, losesAnswer = false;
  Object? Function(Act)? fail;
  int asked = 0;
  @override
  bool get demo => false;
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<Shop?> load() async => down ? throw const Refused(Why.offline) : s;
  @override
  Future<void> send(Act a) async {
    asked++;
    if (down) throw const Refused(Why.offline);
    final e = fail?.call(a);
    if (e != null) throw SupabaseBackend.why(e);
    s = s.after(a);
    if (losesAnswer) {
      losesAnswer = false;
      throw const Refused(Why.offline);
    }
  }

  @override
  Future<void> join(String code) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Act take(String p, [int n = 1]) => Act(kind: Kind.take, part: p, by: 'Edda', n: n);
  Matcher no(Why w) => throwsA(isA<Refused>().having((e) => e.why, 'why', w));

  test('taking lowers the stack, and never below nothing', () {
    var s = demoShop();
    for (var i = 0; i < 7; i++) {
      s = s.after(take('tube'));
    }
    expect(s.part('tube')!.qty, 0);
    expect(() => s.after(take('tube')), no(Why.none));
    expect(() => demoShop().after(take('chain', 7)), no(Why.none));
  });
  test('the same take twice counts once', () {
    final a = take('tube');
    expect(demoShop().after(a).after(a).part('tube')!.qty, 6);
  });
  test('the card comes up when the boxes above it are gone', () {
    var s = demoShop();
    expect(s.cardUp(s.part('tube')!), false);
    s = s.after(take('tube', 4));
    expect(s.cardUp(s.part('tube')!), true);
  });
  test('one card goes once, and comes back with the boxes', () {
    var s = demoShop().after(take('tube', 4));
    final send = Act(kind: Kind.send, part: 'tube', by: 'Edda', n: 10);
    s = s.after(send);
    expect(s.cardUp(s.part('tube')!), false);
    expect(() => s.after(Act(kind: Kind.send, part: 'tube', by: 'Milo', n: 10)), no(Why.sent));
    s = s.after(Act(kind: Kind.arrive, part: 'tube', by: 'Milo', n: 8, of: send.id));
    expect(s.part('tube')!.qty, 11);
    expect(s.away('tube'), null);
    expect(() => s.after(Act(kind: Kind.arrive, part: 'tube', by: 'Milo', n: 8, of: send.id)), no(Why.gone));
  });
  test('a take can be put back once', () {
    final a = take('tube', 2);
    var s = demoShop().after(a);
    s = s.after(Act(kind: Kind.back, part: 'tube', by: 'Edda', of: a.id));
    expect(s.part('tube')!.qty, 7);
    expect(() => s.after(Act(kind: Kind.back, part: 'tube', by: 'Edda', of: a.id)), no(Why.gone));
  });
  test('a shop survives being written down', () {
    final s = demoShop().after(take('tube'));
    expect(Shop.from(s.toJson()).toJson(), s.toJson());
  });

  test('only the shop itself or bad data can refuse an act; everything else is sent again', () {
    Why why(Object e) => SupabaseBackend.why(e).why;
    for (final w in [Why.none, Why.sent, Why.gone, Why.notYours, Why.wait, Why.unknown]) {
      expect(why(PostgrestException(message: w.name, code: 'P0001')), w);
    }
    expect(why(const PostgrestException(message: 'something else', code: 'P0001')), Why.unknown);
    for (final code in ['22P02', '22003', '22007', '23502', '23503', '23514']) {
      expect(why(PostgrestException(message: 'bad data', code: code)), Why.unknown, reason: code);
    }
    for (final code in ['42501', 'PGRST301', 'PGRST303', '40001', '57014', '429', '503', '99999', null]) {
      expect(why(PostgrestException(message: 'JWT expired', code: code)), Why.offline, reason: '$code');
    }
    expect(why(TimeoutException('slow')), Why.offline);
    expect(why(const AuthException('refresh failed')), Why.offline);
  });
  test('Android keeps the sign-in out of backups', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), x = File('android/app/src/main/res/xml/no_backup.xml').readAsStringSync();
    expect(m, allOf(contains('android:allowBackup="false"'), contains('android:dataExtractionRules="@xml/no_backup"')));
    expect('domain="sharedpref"'.allMatches(x).length, 2);
  });

  group('on a bad line', () {
    late Line line;
    late Store store;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      line = Line();
      store = Store(line, await SharedPreferences.getInstance());
      await pumpEventQueue();
    });
    tearDown(() => store.dispose());
    test('takes show at once, wait, and are sent later', () async {
      line.down = true;
      store.act(take('tube'));
      store.act(take('tube'));
      await pumpEventQueue();
      expect(store.shop!.part('tube')!.qty, 5);
      expect((store.waiting, store.offline, line.s.part('tube')!.qty), (2, true, 7));
      line.down = false;
      await store.refresh();
      expect((store.waiting, store.offline, line.s.part('tube')!.qty), (0, false, 5));
    });
    test('they are still there after the app was closed', () async {
      line.down = true;
      store.act(take('tube'));
      await pumpEventQueue();
      final again = Store(line, await SharedPreferences.getInstance());
      expect(again.waiting, 1);
      line.down = false;
      await again.refresh();
      expect(line.s.part('tube')!.qty, 6);
      again.dispose();
    });
    test('an answer that got lost does not take two', () async {
      line.losesAnswer = true;
      store.act(take('tube'));
      await pumpEventQueue();
      await store.refresh();
      expect((line.asked, line.s.part('tube')!.qty, store.shop!.part('tube')!.qty), (2, 6, 6));
    });
    test('two phones after the last one: the second is told', () async {
      line.s = line.s.after(take('chain', 5));
      await store.refresh();
      line.s = line.s.after(take('chain'));
      store.act(take('chain'));
      await pumpEventQueue();
      expect((store.trouble, store.shop!.part('chain')!.qty, line.s.part('chain')!.qty), (Why.none, 0, 0));
    });
    test('ten quick taps take ten, in order', () async {
      final got = [for (var i = 0; i < 10; i++) store.act(take('spoke'))];
      await pumpEventQueue();
      expect(got.where((w) => w == null).length, 9);
      expect((got.last, line.s.part('spoke')!.qty), (Why.none, 0));
    });
    test('a bad act is dropped with a message, and the good act behind it is sent', () async {
      final bad = take('tube'), good = take('chain');
      final ans = store.answer(bad.id);
      line.fail = (a) => a.id == bad.id ? const PostgrestException(message: 'invalid input', code: '22P02') : null;
      store.act(bad);
      store.act(good);
      await pumpEventQueue();
      expect(await ans, Why.unknown);
      expect((store.trouble, store.troubled, store.waiting), (Why.unknown, 'tube', 0));
      expect((line.s.part('tube')!.qty, line.s.part('chain')!.qty), (7, 5));
    });
    test('42501, PGRST301, timeout and 5xx keep the act in the queue', () async {
      for (final err in <Object>[
        const PostgrestException(message: 'denied', code: '42501'),
        const PostgrestException(message: 'expired', code: 'PGRST301'),
        TimeoutException('slow'),
        const PostgrestException(message: 'busy', code: '503'),
      ]) {
        final a = take('spoke');
        final before = line.s.part('spoke')!.qty;
        line.fail = (_) => err;
        store.act(a);
        await pumpEventQueue();
        expect((store.waiting, store.offline, line.s.part('spoke')!.qty), (1, true, before), reason: '$err');
        line.fail = null;
        await store.refresh();
        expect((store.waiting, store.offline, line.s.part('spoke')!.qty), (0, false, before - 1), reason: '$err');
      }
    });
  });
}
