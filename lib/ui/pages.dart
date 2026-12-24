import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/shop.dart';
import '../data/store.dart';
import 'look.dart';
import 'stack.dart';

class Press extends StatefulWidget {
  const Press({super.key, required this.label, required this.onTap, this.color = ink, this.on = Colors.white, this.line = false});
  final String label;
  final VoidCallback? onTap;
  final Color color, on;
  final bool line;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _d = false;
  @override
  Widget build(BuildContext context) {
    final off = widget.onTap == null;
    return AnimatedScale(scale: _d && !off ? .97 : 1, duration: const Duration(milliseconds: 90), child: Material(
      color: widget.line ? Colors.transparent : off ? soft.withValues(alpha: .35) : widget.color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: widget.line ? BorderSide(color: off ? soft.withValues(alpha: .4) : ink, width: 2) : BorderSide.none),
      child: InkWell(borderRadius: BorderRadius.circular(8), onTap: widget.onTap, onHighlightChanged: (v) => setState(() => _d = v), child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 58), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: Center(heightFactor: 1, child: Text(widget.label, textAlign: TextAlign.center, style: type(18, w: 680, color: widget.line ? (off ? soft : ink) : widget.on)))))),
    ));
  }
}

class Quiet extends StatelessWidget {
  const Quiet(this.label, this.onTap, {super.key});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48, minWidth: 48), child: Align(widthFactor: 1, heightFactor: 1, child: Text(label, style: type(16, w: 650).copyWith(decoration: TextDecoration.underline, decorationThickness: 1.5)))));
}

/// The shelves, with every part where it really is.
class Shelves extends StatelessWidget {
  const Shelves({super.key, required this.shop, required this.store, required this.open, required this.who});
  final Shop shop;
  final Store store;
  final void Function(Part, Offset) open;
  final VoidCallback who;
  @override
  Widget build(BuildContext context) {
    final up = shop.toSend.length;
    return LayoutBuilder(builder: (context, box) {
      final per = (box.maxWidth / 210).floor().clamp(2, 6), big = MediaQuery.textScalerOf(context).scale(1) > 1.3;
      return ListView(padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 14), children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(shop.name, style: type(28, w: 780, line: 1.1), textScaler: calm(context)),
            Text(up == 0 ? 'No cards to send' : up == 1 ? 'One red card to send' : '${count(up)} red cards to send', style: type(16, color: soft)),
          ])),
          const SizedBox(width: 12), ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .4), child: Quiet(store.me ?? '', who)),
        ])),
        if (shop.parts.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text('The shelves are empty. Add parts in the database and they show up here.', style: type(17, color: soft))),
        for (var i = 0; i < shop.parts.length; i += per) ...[
          const SizedBox(height: 14),
          SizedBox(height: 146, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
            for (var k = i; k < i + per; k++) Expanded(child: k >= shop.parts.length ? const SizedBox() : _slot(shop.parts[k])),
          ]))),
          ColoredBox(color: shelf, child: Padding(padding: const EdgeInsets.fromLTRB(12, 7, 12, 9), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var k = i; k < i + per; k++) Expanded(child: k >= shop.parts.length ? const SizedBox() : ExcludeSemantics(child: _plate(shop.parts[k], big))),
          ]))),
        ],
        const SizedBox(height: 24),
      ]);
    });
  }

  Widget _slot(Part p) => Semantics(button: true, label: '${p.name}, ${p.size}. ${p.qty} left${shop.away(p.id) != null ? ', more on the way' : shop.cardUp(p) ? ', red card on top' : ''}', child: Builder(builder: (c) => GestureDetector(
    key: ValueKey('slot-${p.id}'),
    behavior: HitTestBehavior.opaque,
    onTap: () => open(p, (c.findRenderObject()! as RenderBox).localToGlobal((c.size! / 2).bottomRight(Offset.zero))),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: ExcludeSemantics(child: SmallStack(part: p, away: shop.away(p.id) != null))),
  )));

  Widget _plate(Part p, bool big) => Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(p.name, maxLines: big ? 2 : 1, overflow: TextOverflow.ellipsis, style: type(16, w: 650, color: Colors.white)),
      Text(shop.away(p.id) != null ? '${shop.away(p.id)!.qty} on the way' : p.size, maxLines: big ? 2 : 1, overflow: TextOverflow.ellipsis, style: type(14, color: const Color(0xffddd5ee))),
    ])),
    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 64), child: FittedBox(fit: BoxFit.scaleDown, child: Text('${p.qty}', style: type(26, w: 800, wide: 85, color: Colors.white, line: 1.15)))),
  ]));
}

/// What went wrong, and with which part when it isn't the one in front of you.
String? went(Store s, [String? here]) {
  final w = s.trouble, p = s.troubled == here ? null : s.shop?.part(s.troubled ?? '');
  return w == null ? null : p == null ? slip(w) : '${p.name}: ${slip(w)}';
}

/// One part.
class PartPage extends StatefulWidget {
  const PartPage({super.key, required this.store, required this.id});
  final Store store;
  final String id;
  @override
  State<PartPage> createState() => _PartPageState();
}

class _PartPageState extends State<PartPage> {
  Act? _last;
  String? _note;
  int? _came;

  bool _do(Act a) {
    widget.store.heard(a.part);
    final why = widget.store.act(a);
    setState(() {
      _note = why == null ? null : slip(why);
      _last = why == null && a.kind == Kind.take ? a : null;
    });
    HapticFeedback.selectionClick();
    return why == null;
  }

  /// The order is only copied once the shop has taken the card, or two people could both order.
  Future<void> _send(Act a) async {
    if (!_do(a) || await widget.store.answer(a.id) != null || !mounted) return;
    _copy(a.part, a.n);
  }

  void _copy(String part, int n) {
    final s = widget.store.shop, p = s?.part(part);
    if (s == null || p == null) return;
    Clipboard.setData(ClipboardData(text: orderText(s, p, n)));
    setState(() => _note = 'The order is copied. Paste it to ${p.supplier}.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.store, builder: (context, _) {
    final shop = widget.store.shop, p = shop?.part(widget.id);
    if (shop == null || p == null) return Scaffold(backgroundColor: wall, body: SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Quiet('Shelves', () => Navigator.pop(context)), Text('This part isn’t on the shelves any more.', style: type(18))]))));
    final me = widget.store.me ?? shop.people.first, away = shop.away(p.id), up = shop.cardUp(p);
    bool take() => _do(Act(kind: Kind.take, part: p.id, by: me));
    final left = p.qty - p.low;
    final unsent = away != null && widget.store.isWaiting(away.id);
    final say = went(widget.store, p.id) ?? _note ?? (unsent
        ? (widget.store.offline ? 'No connection, so the card hasn’t gone yet. Don’t order until it has.' : 'Sending the card.')
        : away != null
        ? '${away.by} sent the card to ${p.supplier} ${ago(away.at)}. ${away.qty} to come.'
        : up ? (p.qty == 0 ? 'None left. Send the card now.' : 'The card is on top. Time to order.') : left == 1 ? 'One more, then the red card is on top.' : '${count(left)} more, then the red card is on top.');
    final undo = _last != null && shop.acts.any((a) => a.id == _last!.id) && !shop.wasPutBack(_last!.id);
    final stack = BoxStack(part: p, away: away != null, onTake: take);
    final head = Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Quiet('Shelves', () => Navigator.pop(context)),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, style: type(28, w: 780, line: 1.1), textScaler: calm(context)), const SizedBox(height: 3), Text(p.size, style: type(16, color: soft))])),
        const SizedBox(width: 12),
        AnimatedSwitcher(duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 200), transitionBuilder: (c, a) => ClipRect(child: SlideTransition(position: Tween(begin: Offset(0, (c.key as ValueKey).value == p.qty ? -.6 : .6), end: Offset.zero).animate(a), child: FadeTransition(opacity: a, child: c))),
            child: Text('${p.qty}', key: ValueKey(p.qty), style: type(60, w: 830, wide: 85, line: 1), textScaler: TextScaler.noScaling)),
      ]),
    ]));
    final foot = Container(color: floor, width: double.infinity, padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + MediaQuery.paddingOf(context).bottom), child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Row(children: [
        Expanded(child: Semantics(liveRegion: true, child: Text(say, style: type(16, line: 1.3)))),
        if (undo) Padding(padding: const EdgeInsets.only(left: 12), child: Quiet('Put it back', () => _do(Act(kind: Kind.back, part: p.id, by: me, of: _last!.id, n: _last!.n))))
        else if (away != null && !unsent && away.by == me && _came == null) Padding(padding: const EdgeInsets.only(left: 12), child: Quiet('Copy the order', () => _copy(p.id, away.qty))),
      ])),
      const SizedBox(height: 10),
      if (_came != null && away != null) ...[
        SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 8, children: [
          Text('How many came?', style: type(18, w: 650)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            _Step('One fewer', '−', _came! > 0 ? () => setState(() => _came = _came! - 1) : null),
            SizedBox(width: 78, child: FittedBox(fit: BoxFit.scaleDown, child: Text('$_came', style: type(28, w: 800)))),
            _Step('One more', '+', _came! < 9999 ? () => setState(() => _came = _came! + 1) : null),
          ]),
        ])),
        const SizedBox(height: 12),
        Press(label: 'Put them on the shelf', onTap: () {
          final n = _came!;
          setState(() => _came = null);
          _do(Act(kind: Kind.arrive, part: p.id, by: me, n: n, of: away.id));
        }),
      ] else if (away != null)
        Row(children: [Expanded(child: Press(label: 'Take one', line: true, onTap: p.qty == 0 ? null : take)), const SizedBox(width: 12), Expanded(child: Press(label: 'They’re here', onTap: () => setState(() => _came = away.qty)))])
      else if (up)
        Row(children: [Expanded(child: Press(label: 'Take one', line: true, onTap: p.qty == 0 ? null : take)), const SizedBox(width: 12), Expanded(child: Press(label: 'Send the card', color: red, onTap: () => _send(Act(kind: Kind.send, part: p.id, by: me, n: p.lot))))])
      else
        Press(label: 'Take one', onTap: take),
    ]))));
    return Scaffold(backgroundColor: wall, body: LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > box.maxHeight && box.maxHeight < 560;
      if (wide) return SafeArea(bottom: false, child: Row(children: [Expanded(child: Column(children: [Expanded(child: stack), Container(height: 14, color: shelf)])), Expanded(child: ColoredBox(color: floor, child: ListView(children: [const SizedBox(height: 8), head, foot])))]));
      return SafeArea(bottom: false, child: CustomScrollView(physics: const ClampingScrollPhysics(), slivers: [SliverFillRemaining(hasScrollBody: false, child: Column(children: [const SizedBox(height: 4), head, const SizedBox(height: 10), Expanded(child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 250), child: SizedBox(height: 250, child: stack))), Container(height: 14, color: shelf), foot]))]));
    }));
  });
}

class _Step extends StatelessWidget {
  const _Step(this.label, this.sign, this.onTap);
  final String label, sign;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(button: true, label: label, excludeSemantics: true, child: Material(color: wall, borderRadius: BorderRadius.circular(8), child: InkWell(borderRadius: BorderRadius.circular(8), onTap: onTap, child: SizedBox(width: 52, height: 52, child: Center(child: Text(sign, style: type(26, w: 700), textScaler: TextScaler.noScaling))))));
}

/// Every red card: on top, or with a supplier.
class Cards extends StatelessWidget {
  const Cards({super.key, required this.shop, required this.open});
  final Shop shop;
  final void Function(Part, Offset) open;
  @override
  Widget build(BuildContext context) {
    final up = shop.toSend, away = shop.orders.where((o) => o.open && shop.part(o.part) != null).toList(), came = shop.orders.where((o) => !o.open && shop.part(o.part) != null).take(20).toList();
    Widget title(String t) => Padding(padding: const EdgeInsets.fromLTRB(20, 22, 20, 8), child: Text(t, style: type(17, w: 700)));
    return ListView(padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 14, bottom: 24), children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text('Red cards', style: type(28, w: 780), textScaler: calm(context))),
      if (up.isEmpty && away.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: Text('They’re all still in their stacks. One comes here when the boxes on top of it are gone.', style: type(17, color: soft, line: 1.35))),
      if (up.isNotEmpty) title('To send'),
      for (final p in up) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: Material(color: red, borderRadius: BorderRadius.circular(4), child: InkWell(onTap: () => open(p, Offset.zero), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, style: type(20, w: 750, color: Colors.white)), Text('${p.supplier}, ${money(p.price * p.lot)}', style: type(15, color: Colors.white, line: 1.4))])),
        const SizedBox(width: 12), Text('${p.lot}', style: type(40, w: 830, wide: 85, color: Colors.white, line: 1)),
      ]))))),
      if (away.isNotEmpty) title('With the supplier'),
      for (final o in away) _row(o, 'Sent by ${o.by} ${ago(o.at)}', '${o.qty}'),
      if (came.isNotEmpty) title('Came back'),
      for (final o in came) _row(o, o.came == o.qty ? '${ago(o.cameAt!)}, all of them' : '${ago(o.cameAt!)}, ${o.came} of ${o.qty}', '${o.came}'),
    ]);
  }

  Widget _row(Order o, String sub, String n) {
    final p = shop.part(o.part)!;
    return InkWell(onTap: () => open(p, Offset.zero), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10), child: Row(children: [
      SizedBox(width: 74, height: 24, child: CustomPaint(painter: BoxEnd(p.look, p.name, p.size, words: false))), const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, style: type(17, w: 650)), Text(o.open ? '$sub to ${p.supplier}' : sub, style: type(15, color: soft, line: 1.35))])),
      const SizedBox(width: 12), Text(n, style: type(24, w: 800, wide: 85)),
    ])));
  }
}

/// Who took what.
class Log extends StatelessWidget {
  const Log({super.key, required this.shop, required this.store});
  final Shop shop;
  final Store store;
  @override
  Widget build(BuildContext context) {
    final acts = shop.acts.where((a) => shop.part(a.part) != null && a.kind != Kind.back).take(200).toList();
    return ListView.builder(padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 14, bottom: 24), itemCount: acts.length + 1, itemBuilder: (context, i) {
      if (i == 0) return Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Who took what', style: type(28, w: 780), textScaler: calm(context)), if (acts.isEmpty) Text('Nothing yet.', style: type(17, color: soft))]));
      final a = acts[i - 1], p = shop.part(a.part)!, back = shop.wasPutBack(a.id), n = a.n == 1 ? 'one' : '${a.n}';
      final what = switch (a.kind) { Kind.take => 'took $n', Kind.send => 'sent the card for ${a.n}', Kind.arrive => 'put ${a.n} on the shelf', Kind.back => '' };
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9), child: Row(children: [
        SizedBox(width: 74, height: 24, child: CustomPaint(painter: BoxEnd(p.look, p.name, p.size, words: false))), const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${a.by} $what', style: type(17, w: 650).copyWith(decoration: back ? TextDecoration.lineThrough : null)), Text('${p.name}, ${ago(a.at)}${back ? ', put back' : ''}', style: type(15, color: soft, line: 1.35))])),
        if (a.kind == Kind.take && !back) Quiet('Put back', () => store.act(Act(kind: Kind.back, part: p.id, by: store.me ?? a.by, of: a.id, n: a.n))),
      ]));
    });
  }
}
