import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/shop.dart';
import 'look.dart';

const _most = 16; // more than this and the boxes would be too thin to see

/// The stack on a part's own page. Swipe the top box off to take it.
class BoxStack extends StatefulWidget {
  const BoxStack({super.key, required this.part, required this.away, required this.onTake});
  final Part part;
  final bool away; // the card is at the supplier
  final bool Function() onTake;
  @override
  State<BoxStack> createState() => _BoxStackState();
}

class _Gone {
  _Gone(this.i, this.dx);
  final int i;
  final double dx;
  final key = UniqueKey();
}

class _BoxStackState extends State<BoxStack> with SingleTickerProviderStateMixin {
  final _gone = <_Gone>[];
  late int _landed = min(widget.part.qty, _most); // boxes from here up are new, and drop in
  late final _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  double _dx = 0, _from = 0;
  bool _swiped = false;

  @override
  void initState() {
    super.initState();
    _back.addListener(() => setState(() => _dx = _from * (1 - Curves.easeOutCubic.transform(_back.value))));
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(BoxStack old) {
    super.didUpdateWidget(old);
    final was = min(old.part.qty, _most), now = min(widget.part.qty, _most);
    if (widget.part.qty < old.part.qty) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        for (var k = 0; k < min(old.part.qty - widget.part.qty, 4); k++) {
          _gone.add(_Gone(was - 1 - k, k == 0 && _swiped ? _dx : 0));
        }
      }
      _dx = 0;
      _swiped = false;
      _landed = min(_landed, now);
    } else if (now > was) {
      _landed = was;
    }
  }

  void _drop(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (_dx.abs() > 90 || (v.abs() > 500 && v.sign == _dx.sign)) {
      _swiped = true;
      if (widget.onTake()) return;
      _swiped = false;
    }
    _from = _dx;
    _back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final p = widget.part, still = MediaQuery.disableAnimationsOf(context), n = min(p.qty, _most), low = min(p.low, _most - 2);
    final w = min(box.maxWidth - 72, 340.0), zone = box.maxHeight, up = !widget.away && p.qty <= p.low;
    final cardH = min(214.0, zone * .52);
    final want = max(11.0, min(min(62.0, (zone - 16) / (max(n, low + 1) + .4)), low == 0 ? 62.0 : (zone - cardH - 8) / low));
    return Semantics(
      label: '${p.qty} ${p.name}, ${p.size}. ${widget.away ? 'The red card is with the supplier.' : up ? 'The red card is on top.' : 'The red card is under ${p.qty - p.low}.'}',
      child: ExcludeSemantics(child: TweenAnimationBuilder(
        tween: Tween(end: want),
        duration: still ? Duration.zero : const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (context, h, _) {
          Widget end(double hh) => SizedBox(width: w, height: hh, child: RepaintBoundary(child: CustomPaint(painter: BoxEnd(p.look, p.name, p.size))));
          final left = (box.maxWidth - w) / 2;
          double at(int i) => i * h + (!widget.away && i >= low && p.qty > p.low ? 12 : 0);
          return Stack(clipBehavior: Clip.none, children: [
            for (var i = 0; i < n; i++)
              if (i < low || widget.away || up) Positioned(key: ValueKey(i), left: left + lean(i), bottom: at(i), child: _Land(fresh: i >= _landed && !still, order: i - _landed, child: _grab(i == n - 1, end(h)))),
            _Card(key: const ValueKey('card'), part: p, up: up, away: widget.away, bottom: min(n, low) * h, left: left - 17, width: w + 34, height: cardH, wait: _landed < n ? (low - _landed) * 70 + 200 : 0),
            for (var i = low; i < n; i++)
              if (!(widget.away || up)) Positioned(key: ValueKey(i), left: left + lean(i), bottom: at(i), child: _Land(fresh: i >= _landed && !still, order: i - _landed + 3, child: _grab(i == n - 1, end(h)))),
            for (final g in _gone)
              Positioned(key: g.key, left: left + lean(g.i), bottom: g.i * h + (g.i >= low && !widget.away ? 12 : 0), child: _Fly(from: g.dx, room: box.maxWidth, onDone: () => setState(() => _gone.remove(g)), child: end(h))),
          ]);
        },
      )),
    );
  });

  Widget _grab(bool top, Widget child) => !top
      ? child
      : GestureDetector(
          onHorizontalDragStart: (_) => _back.stop(),
          onHorizontalDragUpdate: (d) => setState(() => _dx += d.delta.dx),
          onHorizontalDragEnd: _drop,
          child: Transform.translate(offset: Offset(_dx, -min(10.0, _dx.abs() * .12)), child: Transform.rotate(angle: _dx / 2600, child: child)),
        );
}

/// Taken: up a little, then away over the edge.
class _Fly extends StatefulWidget {
  const _Fly({required this.from, required this.room, required this.onDone, required this.child});
  final double from, room;
  final VoidCallback onDone;
  final Widget child;
  @override
  State<_Fly> createState() => _FlyState();
}

class _FlyState extends State<_Fly> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.from == 0 ? 620 : 380))..forward().whenComplete(() {
    if (mounted) widget.onDone();
  });
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: AnimatedBuilder(animation: _c, child: widget.child, builder: (_, child) {
    final way = widget.from < 0 ? -1.0 : 1.0, t = _c.value, lift = widget.from == 0 ? Curves.easeOutCubic.transform(min(1, t / .34)) : 1.0;
    final go = widget.from == 0 ? Curves.easeInCubic.transform(max(0.0, (t - .16) / .84)) : Curves.easeIn.transform(t);
    return Transform.translate(offset: Offset(widget.from + way * go * (widget.room + 60), -lift * 24 + go * 60), child: Transform.rotate(angle: way * (widget.from.abs() / 2600 + go * .22 - lift * .02), child: child));
  }));
}

/// New boxes come down one after another and settle.
class _Land extends StatefulWidget {
  const _Land({required this.fresh, required this.order, required this.child});
  final bool fresh;
  final int order;
  final Widget child;
  @override
  State<_Land> createState() => _LandState();
}

class _LandState extends State<_Land> with SingleTickerProviderStateMixin {
  late final int _wait = max(0, widget.order) * 70;
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: _wait + 520), value: widget.fresh ? 0 : 1);
  @override
  void initState() {
    super.initState();
    if (widget.fresh) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, child: widget.child, builder: (_, child) {
    final t = ((_c.value * (_wait + 520) - _wait) / 520).clamp(0.0, 1.0);
    if (t == 1) return child!;
    final y = t < .62 ? 1 - pow(t / .62, 2) : -.018 * sin((t - .62) / .38 * pi); // falls, then one small bounce
    return Transform.translate(offset: Offset(0, -700.0 * y.abs()), child: Transform.rotate(angle: t < .62 ? .05 * (1 - t / .62) * (widget.order.isEven ? 1 : -1) : 0, child: child));
  });
}

/// The red card: an edge between two boxes, until nothing lies on it. Then it stands up.
class _Card extends StatefulWidget {
  const _Card({super.key, required this.part, required this.up, required this.away, required this.bottom, required this.left, required this.width, required this.height, required this.wait});
  final Part part;
  final bool up, away;
  final double bottom, left, width, height;
  final int wait;
  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> with TickerProviderStateMixin {
  late final _stand = AnimationController(vsync: this, duration: const Duration(milliseconds: 980), reverseDuration: const Duration(milliseconds: 360), value: widget.up ? 1 : 0);
  late final _leave = AnimationController(vsync: this, duration: const Duration(milliseconds: 720), value: widget.away ? 1 : 0);
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  @override
  void didUpdateWidget(_Card old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.disableAnimationsOf(context);
    if (widget.away && !old.away) {
      still ? _leave.value = 1 : _leave.forward(from: 0);
    } else if (!widget.away && old.away) {
      _leave.value = 0;
      _stand.value = 0;
      if (!still) {
        _in.value = 0;
        Future.delayed(Duration(milliseconds: max(0, widget.wait)), () {
          if (!mounted) return;
          _in.forward();
          if (widget.up) _stand.forward();
        });
      } else if (widget.up) {
        _stand.value = 1;
      }
    } else if (widget.up != old.up) {
      if (still) {
        _stand.value = widget.up ? 1 : 0;
      } else if (widget.up) {
        _stand.forward().whenComplete(HapticFeedback.mediumImpact);
      } else {
        _stand.reverse();
      }
    }
  }

  @override
  void dispose() {
    _stand.dispose();
    _leave.dispose();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedPositioned(
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
    left: widget.left, width: widget.width, bottom: widget.bottom,
    child: IgnorePointer(child: AnimatedBuilder(animation: Listenable.merge([_stand, _leave, _in]), builder: (context, _) {
      if (_leave.value == 1) return const SizedBox.shrink();
      final s = _stand.value, t = s < .4 ? 0.0 : Curves.easeOutBack.transform((s - .4) / .6), l = Curves.easeInCubic.transform(_leave.value);
      final slide = (1 - Curves.easeOutCubic.transform(_in.value)) * -(widget.width + 80);
      return Transform.translate(offset: Offset(slide + l * 30, -l * 900), child: Transform.rotate(angle: l * .12, child: t <= 0
          ? _Edge(low: widget.part.low)
          : Transform(alignment: Alignment.bottomCenter, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateX(-(1 - t) * pi / 2 * .97), child: SizedBox(height: widget.height, child: RedCard(part: widget.part)))));
    })),
  );
}

class _Edge extends StatelessWidget {
  const _Edge({required this.low});
  final int low;
  @override
  Widget build(BuildContext context) => SizedBox(height: 12, child: Stack(clipBehavior: Clip.none, children: [
    const Positioned.fill(child: ColoredBox(color: red)),
    Positioned(right: 0, top: 0, child: CustomPaint(painter: _TabPainter(), child: SizedBox(width: 46, height: 42, child: Center(child: Text('$low', style: type(16, w: 800, color: Colors.white), textScaler: TextScaler.noScaling))))),
  ]));
}

class _TabPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) => c.drawPath(Path()..lineTo(s.width, 0)..lineTo(s.width, s.height)..lineTo(s.width / 2, s.height - 9)..lineTo(0, s.height)..close(), Paint()..color = red);
  @override
  bool shouldRepaint(_) => false;
}

/// The face of the card: what to order, and from whom.
class RedCard extends StatelessWidget {
  const RedCard({super.key, required this.part});
  final Part part;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: red, borderRadius: BorderRadius.circular(4)),
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
    child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Order', style: type(19, w: 650, color: Colors.white)),
      Text('${part.lot}', style: type(86, w: 850, wide: 85, color: Colors.white, line: 1)),
      const SizedBox(height: 6),
      Text('from ${part.supplier}', style: type(19, w: 650, color: Colors.white)),
      Text('${money(part.price)} each, ${money(part.price * part.lot)} in all', style: type(16, color: Colors.white, line: 1.4)),
    ])),
  );
}

/// The same stack, small, for the shelves.
class SmallStack extends StatelessWidget {
  const SmallStack({super.key, required this.part, required this.away});
  final Part part;
  final bool away;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SmallPainter(part, away), size: Size.infinite);
}

class _SmallPainter extends CustomPainter {
  const _SmallPainter(this.p, this.away);
  final Part p;
  final bool away;
  @override
  void paint(Canvas c, Size s) {
    final n = min(p.qty, _most), low = min(p.low, _most - 2), up = !away && p.qty <= p.low, w = s.width - 22;
    final h = min(22.0, (s.height - (up ? 46 : 8)) / max(n, 1));
    var y = s.height;
    void card() {
      final r = Paint()..color = red;
      if (up) {
        y -= 40;
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(3, y, s.width - 6, 40), const Radius.circular(2)), r);
        final t = TextPainter(text: TextSpan(text: 'Order ${p.lot}', style: type(17, w: 750, color: Colors.white)), textDirection: TextDirection.ltr)..layout();
        t.paint(c, Offset(13, y + 20 - t.height / 2));
      } else {
        y -= 5;
        c.drawRect(Rect.fromLTWH(3, y, s.width - 6, 5), r);
      }
    }

    final under = min(low, n);
    double? tab;
    for (var i = 0; i <= n; i++) {
      if (!away && i == under) {
        card();
        tab = up ? null : y;
      }
      if (i == n) break;
      y -= h;
      c.save();
      c.translate(11 + lean(i) * .5, y);
      BoxEnd(p.look, p.name, p.size).paint(c, Size(w, h));
      c.restore();
    }
    // the tab hangs in front of the box under it
    if (tab != null) c.drawRect(Rect.fromLTWH(s.width - 21, tab, 18, 15), Paint()..color = red);
  }

  @override
  bool shouldRepaint(_SmallPainter o) => o.p.qty != p.qty || o.away != away || o.p.id != p.id;
}
