import 'dart:math';

/// A part on a shelf. The red card lies on top of the last [low] boxes.
class Part {
  const Part({required this.id, required this.name, required this.size, required this.look, required this.qty, required this.low, required this.lot, required this.supplier, required this.price});
  final String id, name, size, look, supplier;
  final int qty, low, lot, price; // price in pence, for one
  Part withQty(int q) => Part(id: id, name: name, size: size, look: look, qty: q, low: low, lot: lot, supplier: supplier, price: price);
  Map<String, Object?> toJson() => {'id': id, 'name': name, 'size': size, 'look': look, 'qty': qty, 'low': low, 'lot': lot, 'supplier': supplier, 'price': price};
  static Part from(Map j) => Part(id: j['id'], name: j['name'], size: j['size'], look: j['look'], qty: j['qty'], low: j['low'], lot: j['lot'], supplier: j['supplier'], price: j['price']);
}

/// A red card that has gone to the supplier.
class Order {
  const Order({required this.id, required this.part, required this.qty, required this.by, required this.at, this.came, this.cameAt});
  final String id, part, by;
  final int qty;
  final DateTime at;
  final int? came;
  final DateTime? cameAt;
  bool get open => cameAt == null;
  Map<String, Object?> toJson() => {'id': id, 'part': part, 'qty': qty, 'by': by, 'at': at.toUtc().toIso8601String(), 'came': came, 'came_at': cameAt?.toUtc().toIso8601String()};
  static Order from(Map j) => Order(id: j['id'], part: j['part'], qty: j['qty'], by: j['by'], at: DateTime.parse(j['at']).toLocal(), came: j['came'], cameAt: j['came_at'] == null ? null : DateTime.parse(j['came_at']).toLocal());
}

enum Kind { take, back, send, arrive }

/// Something a person did. The phone makes the [id], so the same act sent twice counts once.
class Act {
  Act({String? id, required this.kind, required this.part, required this.by, DateTime? at, this.n = 1, this.of}) : id = id ?? newId(), at = at ?? DateTime.now();
  final String id, part, by;
  final Kind kind;
  final DateTime at;
  final int n;
  final String? of; // the take that's put back, or the order that came
  Map<String, Object?> toJson() => {'id': id, 'kind': kind.name, 'part': part, 'by': by, 'at': at.toUtc().toIso8601String(), 'n': n, 'of': of};
  static Act from(Map j) => Act(id: j['id'], kind: Kind.values.byName(j['kind']), part: j['part'], by: j['by'], at: DateTime.parse(j['at']).toLocal(), n: j['n'], of: j['of']);
}

enum Why { none, sent, gone, notYours, wait, offline, unknown }

class Refused implements Exception {
  const Refused(this.why);
  final Why why;
  @override
  String toString() => 'Refused: ${why.name}';
}

class Shop {
  const Shop({required this.name, required this.people, required this.parts, required this.orders, required this.acts});
  final String name;
  final List<String> people;
  final List<Part> parts;
  final List<Order> orders;
  final List<Act> acts; // newest first

  Part? part(String id) => parts.where((p) => p.id == id).firstOrNull;
  Order? away(String part) => orders.where((o) => o.part == part && o.open).firstOrNull;
  bool cardUp(Part p) => p.qty <= p.low && away(p.id) == null;
  List<Part> get toSend => [for (final p in parts) if (cardUp(p)) p];
  bool wasPutBack(String take) => acts.any((a) => a.kind == Kind.back && a.of == take);

  /// What the shop looks like after [a]. The database follows the same rules.
  Shop after(Act a) {
    if (acts.any((x) => x.id == a.id)) return this;
    final p = part(a.part) ?? (throw const Refused(Why.gone));
    var q = p.qty;
    var os = orders;
    switch (a.kind) {
      case Kind.take:
        if (a.n < 1 || a.n > q) throw const Refused(Why.none);
        q -= a.n;
      case Kind.back:
        final t = acts.where((x) => x.id == a.of && x.kind == Kind.take && x.part == p.id).firstOrNull;
        if (t == null || wasPutBack(t.id)) throw const Refused(Why.gone);
        q += t.n;
      case Kind.send:
        if (away(p.id) != null) throw const Refused(Why.sent);
        if (a.n < 1) throw const Refused(Why.unknown);
        os = [Order(id: a.id, part: p.id, qty: a.n, by: a.by, at: a.at), ...orders];
      case Kind.arrive:
        final o = orders.where((o) => o.id == a.of && o.open && o.part == p.id).firstOrNull;
        if (o == null) throw const Refused(Why.gone);
        if (a.n < 0) throw const Refused(Why.unknown);
        q += a.n;
        os = [for (final x in orders) x.id == o.id ? Order(id: o.id, part: o.part, qty: o.qty, by: o.by, at: o.at, came: a.n, cameAt: a.at) : x];
    }
    return Shop(name: name, people: people, orders: os, acts: [a, ...acts], parts: [for (final x in parts) x.id == p.id ? p.withQty(q) : x]);
  }

  Map<String, Object?> toJson() => {'name': name, 'people': people, 'parts': [for (final p in parts) p.toJson()], 'orders': [for (final o in orders) o.toJson()], 'acts': [for (final a in acts) a.toJson()]};
  static Shop from(Map j) => Shop(name: j['name'], people: [...j['people']], parts: [for (final p in j['parts']) Part.from(p)], orders: [for (final o in j['orders']) Order.from(o)], acts: [for (final a in j['acts']) Act.from(a)]);
}

final _r = Random.secure();
String newId() {
  final b = List.generate(16, (_) => _r.nextInt(256));
  b[6] = b[6] & 15 | 64;
  b[8] = b[8] & 63 | 128;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}
