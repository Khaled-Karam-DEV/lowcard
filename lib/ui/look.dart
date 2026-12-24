import 'dart:math';
import 'package:flutter/material.dart';
import '../data/shop.dart';

const ink = Color(0xff1c1630), wall = Color(0xffcbc4da), floor = Color(0xffb7afc9), shelf = Color(0xff4a3f5e), soft = Color(0xff494060), paper = Color(0xfffaf8ff);
const red = Color(0xffd12f1d); // the card, and nothing else

TextStyle type(double size, {double w = 500, double wide = 100, Color? color, double? line}) =>
    TextStyle(fontFamily: 'Archivo', fontSize: size, height: line, color: color, fontWeight: w >= 700 ? FontWeight.w700 : FontWeight.w500, fontVariations: [FontVariation('wght', w), FontVariation('wdth', wide)], fontFeatures: const [FontFeature.tabularFigures()]);

/// Headings grow with the phone's text size, but stop before words have to break.
TextScaler calm(BuildContext c, [double most = 1.35]) => MediaQuery.textScalerOf(c).clamp(maxScaleFactor: most);

String money(int pence) {
  final s = (pence ~/ 100).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  return pence % 100 == 0 ? '£$s' : '£$s.${(pence % 100).toString().padLeft(2, '0')}';
}

String ago(DateTime t, [DateTime? now]) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return d.inHours == 1 ? 'an hour ago' : '${d.inHours} hours ago';
  return d.inDays == 1 ? 'yesterday' : '${d.inDays} days ago';
}

const _words = ['No', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten'];
String count(int n) => n >= 0 && n < _words.length ? _words[n] : '$n';

String slip(Why w) => switch (w) {
  Why.none => 'Someone took the last one first.',
  Why.sent => 'That card has already gone.',
  Why.gone => 'That was already dealt with on another phone.',
  Why.notYours => 'This phone isn’t part of the workshop any more.',
  Why.wait => 'Too many wrong codes. Try again in 15 minutes.',
  Why.offline => 'No connection.',
  Why.unknown => 'That didn’t work. Try once more.',
};

String orderText(Shop s, Part p, int n) => 'Order from ${s.name}\n$n × ${p.name}, ${p.size}\n${money(p.price)} each, ${money(p.price * n)} in all';

class Print {
  const Print(this.box, this.side, this.panel, this.mark, this.text, this.small);
  final Color box, side, panel, mark, text, small;
}

const _w = Color(0xfffdfbf4), _y = Color(0xfff4d13d);
const prints = <String, Print>{
  'tube': Print(Color(0xff2b3f9e), Color(0xff1f2f7c), _y, Color(0xff2b3f9e), Colors.white, _y),
  'chain': Print(_w, Color(0xffd5d0c0), Color(0xff14694d), _w, Color(0xff14694d), Color(0xff14694d)),
  'pads': Print(_y, Color(0xffc9a51f), ink, _y, ink, ink),
  'cable': Print(Color(0xff14694d), Color(0xff0c4c37), Color(0xffbfe6c4), Color(0xff14694d), Color(0xffe9f7e6), Color(0xffbfe6c4)),
  'tape': Print(Color(0xffefa3c6), Color(0xffc9759d), Color(0xff5b2a6e), Color(0xffefa3c6), Color(0xff4b1f5c), Color(0xff4b1f5c)),
  'sealant': Print(Color(0xffa6d468), Color(0xff7ba83f), _w, Color(0xff2f6b1c), Color(0xff1f4a12), Color(0xff1f4a12)),
  'tyre': Print(Color(0xff2a2338), Color(0xff15101f), _w, Color(0xff2a2338), _w, Color(0xffd9d2ea)),
  'spoke': Print(Color(0xff6a55cc), Color(0xff4c3aa3), _w, Color(0xff6a55cc), Colors.white, Colors.white),
};

/// The end of one box, as you'd see it on a shelf.
class BoxEnd extends CustomPainter {
  const BoxEnd(this.look, this.name, this.size, {this.words = true});
  final String look, name, size;
  final bool words;
  @override
  void paint(Canvas c, Size s) {
    final p = prints[look] ?? prints['tube']!, lip = max(2.0, s.height * .12), h = s.height - lip;
    final f = Paint()..isAntiAlias = true;
    c.clipRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(min(3, s.height * .08))));
    c.drawRect(Offset.zero & s, f..color = p.side);
    c.drawRect(Rect.fromLTWH(0, 0, s.width, h), f..color = p.box);
    final pw = s.width * .26;
    c.drawRect(Rect.fromLTWH(0, 0, pw, h), f..color = p.panel);
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, pw, h));
    c.translate(pw / 2, h / 2);
    c.scale(min(h / 54, pw / 74));
    _mark(c, p.mark);
    c.restore();
    if (!words || h < 13) {
      c.drawRect(Rect.fromLTWH(pw + s.width * .06, h * .36, s.width * .4, h * .28), f..color = p.text);
      return;
    }
    TextPainter t(String x, double fs, double w, double wd, Color col, double room) {
      TextPainter at(double fs) => TextPainter(text: TextSpan(text: x, style: type(fs, w: w, wide: wd, color: col, line: 1)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
      final a = at(fs);
      return a.width <= room ? a : at(fs * room / a.width);
    }

    final r = t(size, min(h * .25, 13), 700, 80, p.small, s.width * .24);
    r.paint(c, Offset(s.width * .87 - r.width, (h - r.height) / 2));
    final n = t(name.toUpperCase(), h * .52, 820, 75, p.text, s.width * .87 - r.width - pw - s.width * .08);
    n.paint(c, Offset(pw + s.width * .045, (h - n.height) / 2));
  }

  void _mark(Canvas c, Color col) {
    final l = Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = 6..strokeCap = StrokeCap.round, f = Paint()..color = col;
    switch (look) {
      case 'tube':
        c.drawCircle(Offset.zero, 17, l);
        c.drawLine(const Offset(12, 12), const Offset(19, 19), l);
      case 'chain':
        for (final x in [-24.0, 0.0, 24.0]) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 0), width: 18, height: 20), const Radius.circular(9)), l..strokeWidth = 5);
          c.drawCircle(Offset(x + 12, 0), 3.4, f);
        }
      case 'pads':
        for (final x in [-13.0, 13.0]) {
          c.drawRRect(RRect.fromRectAndCorners(Rect.fromCenter(center: Offset(x, 3), width: 20, height: 28), topLeft: const Radius.circular(9), topRight: const Radius.circular(9), bottomLeft: const Radius.circular(2), bottomRight: const Radius.circular(2)), f);
          c.drawRect(Rect.fromCenter(center: Offset(x, -15), width: 7, height: 9), f);
        }
      case 'cable':
        for (final r in [18.0, 11.0]) {
          c.drawCircle(Offset.zero, r, l..strokeWidth = 3.4);
        }
        c.drawLine(const Offset(18, 0), const Offset(30, 18), l);
      case 'tape':
        final q = Path()..moveTo(0, 0);
        for (var a = 0.0; a < 5.2 * pi; a += .15) {
          q.lineTo(cos(a) * a * 1.18, sin(a) * a * 1.18);
        }
        c.drawPath(q, l..strokeWidth = 4);
      case 'sealant':
        c.drawPath(Path()..moveTo(0, -21)..cubicTo(6, -8, 14, -1, 14, 7)..arcToPoint(const Offset(-14, 7), radius: const Radius.circular(14))..cubicTo(-14, -1, -6, -8, 0, -21), f);
      case 'tyre':
        for (var i = -3; i < 4; i++) {
          c.drawPath(Path()..moveTo(i * 11.0 - 6, -18)..lineTo(i * 11.0 + 5, 0)..lineTo(i * 11.0 - 6, 18), l..strokeWidth = 4.6..strokeCap = StrokeCap.butt);
        }
      default:
        for (var i = 0; i < 12; i++) {
          final a = i * pi / 6 + .13;
          c.drawLine(Offset(cos(a) * 5, sin(a) * 5), Offset(cos(a) * 20, sin(a) * 20), l..strokeWidth = 2.6);
        }
    }
  }

  @override
  bool shouldRepaint(BoxEnd o) => o.look != look || o.name != name || o.size != size || o.words != words;
}

/// Boxes never land quite straight.
double lean(int i) => const [0.0, 3.0, -2.0, 2.0, -1.5, 4.0, -.5, 1.5, -3.0][i % 9];
