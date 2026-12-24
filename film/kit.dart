// Pictures of the real app, one frame at a time, out of a widget test.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lowcard/data/shop.dart';
import 'package:lowcard/data/store.dart';
import 'package:lowcard/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const frame = Duration(microseconds: 16667);
final whole = GlobalKey();

class Still implements Backend {
  Still(this.s);
  Shop s;
  @override
  bool get demo => true;
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<Shop?> load() async => s;
  @override
  Future<void> send(Act a) async => s = s.after(a);
  @override
  Future<void> join(String code) async {}
}

Future<Store> start(WidgetTester t, {Shop? shop, Size size = const Size(393, 852), double text = 1, bool still = false, double top = 54, double bottom = 24, String? me = 'Edda', Backend? backend}) async {
  await t.runAsync(() async {
    final f = FontLoader('Archivo')..addFont(Future.value(ByteData.sublistView(File('assets/Archivo.ttf').readAsBytesSync())));
    await f.load();
  });
  t.view.devicePixelRatio = 3;
  t.view.physicalSize = size * 3;
  t.view.padding = t.view.viewPadding = FakeViewPadding(top: top * 3, bottom: bottom * 3);
  t.platformDispatcher.textScaleFactorTestValue = text;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({'me': ?me});
  final store = Store(backend ?? Still(shop ?? invented()), await SharedPreferences.getInstance());
  addTearDown(store.dispose);
  await t.pumpWidget(RepaintBoundary(key: whole, child: Lowcard(store: store)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
  return store;
}

Future<void> save(WidgetTester t, String path, {double ratio = 1}) async {
  final b = whole.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final i = await b.toImage(pixelRatio: ratio);
    final d = await i.toByteData(format: ui.ImageByteFormat.png);
    i.dispose();
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(d!.buffer.asUint8List());
  });
}

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}
