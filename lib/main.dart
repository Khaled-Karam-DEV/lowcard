import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/demo.dart';
import 'data/shop.dart';
import 'data/store.dart';
import 'data/supabase.dart';
import 'ui/look.dart';
import 'ui/pages.dart';

const _url = String.fromEnvironment('SUPABASE_URL'), _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, systemNavigationBarColor: floor, systemNavigationBarIconBrightness: Brightness.dark));
  final p = await SharedPreferences.getInstance();
  final Backend b = _url.isEmpty || _key.isEmpty ? DemoBackend(p) : await SupabaseBackend.open(_url, _key);
  runApp(Lowcard(store: Store(b, p)));
}

class Lowcard extends StatelessWidget {
  const Lowcard({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Lowcard',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, fontFamily: 'Archivo', scaffoldBackgroundColor: wall, colorScheme: ColorScheme.fromSeed(seedColor: ink, primary: ink, surface: wall, onSurface: ink), splashColor: ink.withValues(alpha: .08), highlightColor: ink.withValues(alpha: .06), textSelectionTheme: const TextSelectionThemeData(cursorColor: ink)),
    home: Home(store: store),
  );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.store});
  final Store store;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int _tab = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) widget.store.refresh();
  }

  void _open(Part p, Offset from) {
    final size = MediaQuery.sizeOf(context), at = from == Offset.zero ? Alignment.center : Alignment(from.dx / size.width * 2 - 1, from.dy / size.height * 2 - 1);
    final still = MediaQuery.disableAnimationsOf(context);
    Navigator.push(context, PageRouteBuilder(
      transitionDuration: Duration(milliseconds: still ? 0 : 320), reverseTransitionDuration: Duration(milliseconds: still ? 0 : 220),
      pageBuilder: (_, _, _) => PartPage(store: widget.store, id: p.id),
      transitionsBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(opacity: CurvedAnimation(parent: a, curve: const Interval(0, .5)), child: ScaleTransition(scale: Tween(begin: .72, end: 1.0).animate(c), alignment: at, child: child));
      },
    ));
  }

  void _who(Shop s) => showModalBottomSheet(context: context, backgroundColor: paper, isScrollControlled: true, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))), builder: (c) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
    Text('Who’s holding the phone?', style: type(22, w: 750)), const SizedBox(height: 14),
    for (final n in s.people) Padding(padding: const EdgeInsets.only(bottom: 10), child: Press(label: n, line: n != widget.store.me, onTap: () {
      widget.store.setMe(n);
      Navigator.pop(c);
    })),
    if (widget.store.backend.demo) Center(child: Quiet('Start the demo again', () {
      widget.store.startAgain();
      Navigator.pop(c);
    })),
  ]))));

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.store, builder: (context, _) {
    final store = widget.store, s = store.shop;
    if (s == null) return Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: !store.loaded ? const SizedBox() : store.offline ? _Say('No connection', 'Lowcard needs the internet once, to fetch your shelves. After that it works without.', 'Try again', store.refresh) : _Join(store: store))));
    if (store.me == null || !s.people.contains(store.me)) {
      return Scaffold(body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Who’s holding the phone?', style: type(30, w: 780, line: 1.15)), const SizedBox(height: 8),
        Text('So ${s.name} knows who took what.', style: type(17, color: soft)), const SizedBox(height: 24),
        for (final n in s.people) Padding(padding: const EdgeInsets.only(bottom: 12), child: Press(label: n, onTap: () => store.setMe(n))),
      ]))))));
    }
    final up = s.toSend.length;
    final trouble = store.trouble;
    return PopScope(canPop: _tab == 0, onPopInvokedWithResult: (did, _) {
      if (!did) setState(() => _tab = 0);
    }, child: Scaffold(
      body: SafeArea(bottom: false, child: Column(children: [
        Expanded(child: switch (_tab) { 0 => Shelves(shop: s, store: store, open: _open, who: () => _who(s)), 1 => Cards(shop: s, open: _open), _ => Log(shop: s, store: store) }),
        if (trouble != null) _Strip(slip(trouble), 'OK', () => setState(store.heard))
        else if (store.offline) _Strip(store.waiting == 0 ? 'No connection. This is the last we heard.' : store.waiting == 1 ? 'No connection. One thing is waiting to be sent.' : 'No connection. ${store.waiting} things are waiting to be sent.', 'Try now', store.refresh),
      ])),
      bottomNavigationBar: ColoredBox(color: floor, child: SafeArea(top: false, child: Row(children: [
        for (final (i, t) in ['Shelves', up == 0 ? 'Cards' : 'Cards, $up', 'Who took what'].indexed)
          Expanded(flex: i == 2 ? 4 : 3, child: Semantics(selected: _tab == i, button: true, child: InkWell(onTap: () => setState(() => _tab = i), child: Container(
            constraints: const BoxConstraints(minHeight: 58), padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(border: Border(top: BorderSide(width: 4, color: _tab == i ? ink : Colors.transparent))),
            child: Center(heightFactor: 1, child: Text(t, textAlign: TextAlign.center, textScaler: calm(context, 1.3), style: type(16, w: _tab == i ? 720 : 520))),
          )))),
      ]))),
    ));
  });
}

class _Strip extends StatelessWidget {
  const _Strip(this.text, this.does, this.onTap);
  final String text, does;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ColoredBox(color: paper, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4), child: Row(children: [Expanded(child: Semantics(liveRegion: true, child: Text(text, style: type(15, line: 1.3)))), const SizedBox(width: 12), Quiet(does, onTap)])));
}

class _Say extends StatelessWidget {
  const _Say(this.title, this.text, this.does, this.onTap);
  final String title, text, does;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: type(28, w: 780)), const SizedBox(height: 8), Text(text, style: type(17, color: soft, line: 1.35)), const SizedBox(height: 22), Press(label: does, onTap: onTap)]));
}

/// Only with Supabase: a new phone needs the workshop's code once.
class _Join extends StatefulWidget {
  const _Join({required this.store});
  final Store store;
  @override
  State<_Join> createState() => _JoinState();
}

class _JoinState extends State<_Join> {
  final _code = TextEditingController();
  String? _bad;
  bool _busy = false;
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() => _busy = true);
    try {
      await widget.store.backend.join(_code.text.trim());
      await widget.store.refresh();
    } on Refused catch (e) {
      _bad = e.why == Why.offline ? 'No connection.' : 'That code doesn’t open a workshop.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Center(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text('Your workshop’s code', style: type(28, w: 780)), const SizedBox(height: 16),
    TextField(controller: _code, autocorrect: false, style: type(20), onSubmitted: (_) => _go(), decoration: InputDecoration(filled: true, fillColor: paper, labelText: 'Code', errorText: _bad, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)))),
    const SizedBox(height: 16), Press(label: 'Open the shelves', onTap: _busy ? null : _go),
  ])));
}

/// Used by the tests and the film.
Shop invented([DateTime? now]) => demoShop(now);
