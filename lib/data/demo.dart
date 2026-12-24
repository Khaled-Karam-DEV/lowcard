import 'shop.dart';

/// Tarn Cycles is invented, and so is everyone in it.
Shop demoShop([DateTime? now]) {
  final n = now ?? DateTime.now();
  DateTime ago(int h, [int m = 0]) => n.subtract(Duration(hours: h, minutes: m));
  Act take(String part, String by, DateTime at, [int k = 1]) => Act(kind: Kind.take, part: part, by: by, at: at, n: k);
  final cable = Order(id: newId(), part: 'cable', qty: 12, by: 'Milo', at: ago(26));
  return Shop(
    name: 'Tarn Cycles',
    people: const ['Edda', 'Milo', 'Priya'],
    parts: const [
      Part(id: 'tube', name: 'Inner tube', size: '700×25', look: 'tube', qty: 7, low: 3, lot: 10, supplier: 'Fenwick Rubber', price: 320),
      Part(id: 'chain', name: 'Chain', size: '11 speed', look: 'chain', qty: 6, low: 2, lot: 6, supplier: 'Marsh & Pell', price: 1850),
      Part(id: 'pads', name: 'Brake pads', size: 'Disc, pair', look: 'pads', qty: 4, low: 3, lot: 12, supplier: 'Marsh & Pell', price: 740),
      Part(id: 'cable', name: 'Gear cable', size: '2.1 m', look: 'cable', qty: 2, low: 4, lot: 12, supplier: 'Orrin Cable Co.', price: 210),
      Part(id: 'tape', name: 'Bar tape', size: '2 rolls', look: 'tape', qty: 8, low: 2, lot: 8, supplier: 'Marsh & Pell', price: 1195),
      Part(id: 'sealant', name: 'Sealant', size: '120 ml', look: 'sealant', qty: 3, low: 3, lot: 6, supplier: 'Fenwick Rubber', price: 560),
      Part(id: 'tyre', name: 'Tyre', size: '700×28', look: 'tyre', qty: 5, low: 2, lot: 4, supplier: 'Fenwick Rubber', price: 2899),
      Part(id: 'spoke', name: 'Spokes', size: '292 mm, 20', look: 'spoke', qty: 9, low: 4, lot: 10, supplier: 'Orrin Cable Co.', price: 875),
    ],
    orders: [cable],
    acts: [
      take('pads', 'Priya', ago(0, 40)), take('sealant', 'Edda', ago(2, 5)), take('tube', 'Milo', ago(3, 20), 2), take('chain', 'Edda', ago(5)),
      Act(id: cable.id, kind: Kind.send, part: 'cable', by: 'Milo', at: cable.at, n: 12), take('cable', 'Milo', ago(26, 5)), take('tyre', 'Priya', ago(28)),
    ],
  );
}
