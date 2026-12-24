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

  static Refused _why(Object e) {
    if (e is PostgrestException) {
      for (final w in Why.values) {
        if (e.message == w.name) return Refused(w);
      }
      return Refused(e.code == '42501' || e.code == 'PGRST301' || e.code == 'PGRST303' ? Why.notYours : e.code != null && e.code!.startsWith('5') && e.code!.length == 3 ? Why.offline : Why.unknown);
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
      throw _why(e);
    }
  }

  @override
  Future<void> send(Act a) async {
    try {
      await _db.rpc('act', params: {'a': a.toJson()}).timeout(const Duration(seconds: 12));
    } catch (e) {
      throw _why(e);
    }
  }

  @override
  Future<void> join(String code) async {
    try {
      if (_db.auth.currentSession == null) await _db.auth.signInAnonymously();
      await _db.rpc('join_shop', params: {'code': code});
    } catch (e) {
      throw _why(e);
    }
  }
}
