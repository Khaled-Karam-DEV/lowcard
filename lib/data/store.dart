import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'demo.dart';
import 'shop.dart';

/// Where the shop is kept. The demo and Supabase both answer to this.
abstract class Backend {
  bool get demo;
  Future<Shop?> load();
  Future<void> send(Act a);
  Stream<void> get changes;
  Future<void> join(String code);
}

class DemoBackend implements Backend {
  DemoBackend(this._p);
  final SharedPreferences _p;
  @override
  bool get demo => true;
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<Shop?> load() async {
    final s = _p.getString('demo-shop');
    if (s != null) {
      try {
        return Shop.from(jsonDecode(s));
      } catch (_) {} // written by an older version: start again
    }
    final d = demoShop();
    await _p.setString('demo-shop', jsonEncode(d.toJson()));
    return d;
  }

  @override
  Future<void> send(Act a) async => _p.setString('demo-shop', jsonEncode((await load())!.after(a).toJson()));
  @override
  Future<void> join(String code) async {}
  Future<void> reset() => _p.remove('demo-shop');
}

/// The shop as this phone sees it: the last copy it loaded, plus whatever it hasn't managed to send yet.
class Store extends ChangeNotifier {
  Store(this.backend, this._p) {
    _sub = backend.changes.listen((_) => refresh());
    final w = _p.getString('waiting'), c = _p.getString('copy');
    try {
      if (w != null) _waiting.addAll([for (final a in jsonDecode(w)) Act.from(a)]);
      if (c != null && !backend.demo) _base = Shop.from(jsonDecode(c));
    } catch (_) {}
    me = _p.getString('me');
    refresh();
  }
  final Backend backend;
  final SharedPreferences _p;
  late final StreamSubscription<void> _sub;
  Timer? _again;
  Shop? _base;
  final List<Act> _waiting = [];
  Why? trouble;
  String? troubled; // the part it was about
  bool offline = false, loaded = false;
  bool _busy = false;
  String? me;

  /// This phone did it, but the shop hasn't said yes yet.
  bool isWaiting(String act) => !backend.demo && _waiting.any((a) => a.id == act);
  final _hopes = <String, Completer<Why?>>{};

  /// What the shop says to an act that's just been done: nothing if it's fine, or why not. Comes when it comes.
  Future<Why?> answer(String act) => (_hopes[act] ??= Completer()).future;

  int get waiting => backend.demo ? 0 : _waiting.length;
  Shop? get shop {
    var s = _base;
    for (final a in _waiting) {
      try {
        s = s?.after(a);
      } on Refused catch (_) {} // the shop will say so when it's sent
    }
    return s;
  }

  void setMe(String who) {
    me = who;
    _p.setString('me', who);
    notifyListeners();
  }

  /// Shows at once, is written down before it's sent, and is sent until the shop answers.
  /// Returns why not, if this phone already knows.
  Why? act(Act a) {
    final s = shop;
    if (s == null) return Why.offline;
    try {
      s.after(a);
    } on Refused catch (e) {
      return e.why;
    }
    _waiting.add(a);
    _keep();
    notifyListeners();
    _push();
    return null;
  }

  void _keep() => _p.setString('waiting', jsonEncode([for (final a in _waiting) a.toJson()]));

  Future<void> refresh() => _push(reload: true);

  bool _reloadAfter = false;
  Future<void> _push({bool reload = false}) async {
    if (_busy) {
      _reloadAfter |= reload;
      return;
    }
    _busy = true;
    var changed = reload;
    try {
      while (_waiting.isNotEmpty) {
        final a = _waiting.first;
        Why? no;
        try {
          await backend.send(a);
          _base = _base == null ? null : _settle(_base!, a);
        } on Refused catch (e) {
          if (e.why == Why.offline) rethrow;
          no = trouble = e.why;
          troubled = a.part;
          changed = true;
        }
        _waiting.removeAt(0);
        _keep();
        _hopes.remove(a.id)?.complete(no);
      }
      if (changed) _base = await backend.load();
      offline = false;
      _again?.cancel();
      if (!backend.demo && _base != null) _p.setString('copy', jsonEncode(_base!.toJson()));
    } catch (_) {
      offline = true;
      _again?.cancel();
      _again = Timer(const Duration(seconds: 5), refresh);
    }
    loaded = true;
    _busy = false;
    if (_closed) return _again?.cancel();
    notifyListeners();
    if (_reloadAfter || (_waiting.isNotEmpty && !offline)) {
      final r = _reloadAfter;
      _reloadAfter = false;
      unawaited(_push(reload: r));
    }
  }

  static Shop _settle(Shop s, Act a) {
    try {
      return s.after(a);
    } on Refused catch (_) {
      return s;
    }
  }

  void heard([String? part]) {
    if (part != null && troubled != part) return;
    trouble = null;
    troubled = null;
  }

  Future<void> startAgain() async {
    final b = backend;
    if (b is DemoBackend) {
      await b.reset();
      await refresh();
    }
  }

  bool _closed = false;
  @override
  void dispose() {
    _closed = true;
    _sub.cancel();
    _again?.cancel();
    super.dispose();
  }
}
