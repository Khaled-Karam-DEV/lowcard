// Films the real app at 60 frames a second:
//   FFMPEG=path/to/ffmpeg FOOTAGE=folder flutter test film/shoot.dart --plain-name take
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lowcard/data/shop.dart';
import 'package:lowcard/data/store.dart';
import 'package:lowcard/main.dart';
import 'package:lowcard/ui/stack.dart';
import 'kit.dart';

final _env = Platform.environment;

class Camera {
  Camera(this.t, this.name, this.ratio);
  final WidgetTester t;
  final String name;
  final double ratio;
  late final Process _p;
  int n = 0;
  final touches = <Map<String, Object>>[]; // where the finger is, frame by frame
  final marks = <String, int>{};
  Offset? finger;

  Future<void> roll() => t.runAsync(() async {
    final s = t.view.physicalSize / t.view.devicePixelRatio * ratio, dir = _env['FOOTAGE']!;
    _p = await Process.start(_env['FFMPEG']!, ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${s.width.ceil()}x${s.height.ceil()}', '-r', '60', '-i', '-', '-vf', 'pad=ceil(iw/2)*2:ceil(ih/2)*2,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-c:v', 'libx264', '-preset', 'fast', '-crf', '12', '-g', '10', '$dir/$name.mp4']);
    _p.stderr.transform(utf8.decoder).listen(stdout.write);
  });
  Future<void> shoot(int frames) async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(whole));
    for (var i = 0; i < frames; i++) {
      await t.pump(frame);
      await t.runAsync(() async {
        final im = await b.toImage(pixelRatio: ratio), d = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
        im.dispose();
        _p.stdin.add(d!.buffer.asUint8List());
        if (n % 8 == 0) await _p.stdin.flush();
      });
      if (finger != null) touches.add({'f': n, 'x': finger!.dx, 'y': finger!.dy});
      n++;
    }
  }

  Future<void> tap(Finder f, {int hold = 6, String? mark}) async {
    finger = t.getCenter(f);
    final g = await t.startGesture(finger!);
    if (mark != null) marks[mark] = n;
    await shoot(hold);
    await g.up();
    finger = null;
  }

  Future<void> cut() => t.runAsync(() async {
    await _p.stdin.close();
    final code = await _p.exitCode;
    if (code != 0) throw StateError('ffmpeg stopped with $code');
    File('${_env['FOOTAGE']}/$name.json').writeAsStringSync(jsonEncode({'frames': n, 'marks': marks, 'touches': touches}));
  });
}

/// A line that can be cut.
class Cuttable extends Still {
  Cuttable(super.s);
  bool down = false;
  @override
  bool get demo => false;
  @override
  Future<Shop?> load() async => down ? throw const Refused(Why.offline) : super.load();
  @override
  Future<void> send(Act a) async => down ? throw const Refused(Why.offline) : super.send(a);
}

void main() {
  final take = find.text('Take one');
  Future<void> open(WidgetTester t, String id) async {
    await t.tap(find.byKey(ValueKey('slot-$id')));
    await settle(t);
  }

  void film(String name, Future<void> Function(WidgetTester, Camera) act, {double ratio = 2.5}) => testWidgets(name, (t) => act(t, Camera(t, name, ratio)), timeout: const Timeout(Duration(minutes: 5)));

  film('take', (t, c) async {
    await start(t);
    await open(t, 'tube');
    await c.roll();
    await c.shoot(26);
    for (var i = 0; i < 3; i++) {
      await c.tap(take, mark: 'take$i');
      await c.shoot(58);
    }
    await c.shoot(30);
    await c.cut();
  });
  film('card', (t, c) async {
    final s = await start(t);
    s.act(Act(kind: Kind.take, part: 'tube', by: 'Edda', n: 3));
    await open(t, 'tube');
    await c.roll();
    await c.shoot(40);
    await c.tap(take, mark: 'last');
    await c.shoot(150);
    await c.tap(find.text('Send the card'), mark: 'send');
    await c.shoot(100);
    await c.cut();
  }, ratio: 3);
  film('swipe', (t, c) async {
    await start(t);
    await open(t, 'chain');
    await c.roll();
    await c.shoot(20);
    final r = t.getRect(find.byType(BoxStack));
    for (final m in ['swipe0', 'swipe1']) {
      final left = t.widget<BoxStack>(find.byType(BoxStack)).part.qty;
      var at = Offset(r.center.dx - 30, r.bottom - 12 - (left - .5) * 62);
      final g = await t.startGesture(at);
      c.finger = at;
      c.marks[m] = c.n;
      for (var i = 0; i < 18; i++) {
        at += Offset(2 + i * .75, 0);
        await g.moveTo(at);
        c.finger = at;
        await c.shoot(1);
      }
      await g.up();
      c.finger = null;
      await c.shoot(46);
    }
    await c.shoot(20);
    await c.cut();
  });
  for (final who in ['Edda', 'Milo']) {
    film('here-$who', (t, c) async {
      final s = await start(t, me: who);
      s.act(Act(kind: Kind.take, part: 'tube', by: 'Edda', n: 4));
      final o = Act(kind: Kind.send, part: 'tube', by: 'Edda', n: 10);
      s.act(o);
      await open(t, 'tube');
      if (who == 'Milo') {
        await t.tap(find.text('They’re here'));
        await settle(t, 200);
      }
      await c.roll();
      await c.shoot(40);
      if (who == 'Milo') {
        await c.tap(find.text('Put them on the shelf'), mark: 'here');
      } else {
        await c.shoot(12); // word travels
        c.marks['here'] = c.n;
        s.act(Act(kind: Kind.arrive, part: 'tube', by: 'Milo', n: 10, of: o.id));
      }
      await c.shoot(170);
      await c.cut();
    });
  }
  film('offline', (t, c) async {
    final line = Cuttable(invented());
    final s = await start(t, backend: line);
    line.down = true;
    s.act(Act(kind: Kind.take, part: 'tyre', by: 'Edda'));
    s.act(Act(kind: Kind.take, part: 'tape', by: 'Edda'));
    await settle(t, 200);
    await c.roll();
    await c.shoot(60);
    line.down = false;
    c.marks['back'] = c.n;
    await c.tap(find.text('Try now'));
    await c.shoot(70);
    await c.cut();
  });
  film('shelves', (t, c) async {
    await start(t);
    await c.roll();
    await c.shoot(30);
    final p = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (var i = 1; i <= 80; i++) {
      p.jumpTo(p.maxScrollExtent * Curves.easeInOutCubic.transform(i / 80));
      await c.shoot(1);
    }
    await c.shoot(50);
    await c.cut();
  });
}
