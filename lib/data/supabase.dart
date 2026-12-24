import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'shop.dart';
import 'store.dart';

class SupabaseBackend implements Backend {
  SupabaseBackend(this._db) {
    _db.auth.onAuthStateChange.listen((_) => _listen());
  }
  static Future<SupabaseBackend> open(String url, String key) async {
    await Supabase.initialize(url: url, publishableKey: key);
    return SupabaseBackend(Supabase.instance.client);
  }

  final SupabaseClient _db;
  final _changes = StreamController<void>.broadcast();
  RealtimeChannel? _channel;
  void _listen() {
    if (_channel != null || _db.auth.currentSession == null) return;
    void heard(PostgresChangePayload _) => _changes.add(null);
    _channel = _db.channel('shop')
      ..onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public', table: 'acts', callback: heard)
      ..subscribe();
  }

  @override
  bool get demo => false;
  @override
  Stream<void> get changes => _changes.stream;

  /// Only the shop's own rules (P0001) or bad data (22xxx, 23502, 23503, 23514) can refuse an act. Anything else,
  /// like a sign-in that ran out (including 42501) or a server that's busy, is no answer at all, so the act is kept.
  static Refused why(Object e) {
    if (e is PostgrestException) {
      if (e.code == 'P0001') {
        for (final w in Why.values) {
          if (e.message == w.name) return Refused(w);
        }
        return const Refused(Why.unknown);
      }
      final c = e.code;
      if (c != null && (c.startsWith('22') || c == '23502' || c == '23503' || c == '23514')) {
        return const Refused(Why.unknown);
      }
    }
    return const Refused(Why.offline);
  }

  @override
  Future<Shop?> load() async {
    if (_db.auth.currentSession == null) return null;
    try {
      final j = await _db.rpc('my_shop').timeout(const Duration(seconds: 12));
      return j == null ? null : Shop.from(j as Map);
    } catch (e) {
      throw why(e);
    }
  }

  @override
  Future<void> send(Act a) async {
    try {
      await _db.rpc('act', params: {'a': a.toJson()}).timeout(const Duration(seconds: 12));
    } catch (e) {
      throw why(e);
    }
  }

  @override
  Future<void> join(String code) async {
    final Object? no;
    try {
      if (_db.auth.currentSession == null) await _db.auth.signInAnonymously();
      no = await _db.rpc('join_shop', params: {'code': code}).timeout(const Duration(seconds: 12));
    } catch (e) {
      throw why(e);
    }
    if (no != null) throw Refused(Why.values.asNameMap()[no] ?? Why.unknown);
  }
}
