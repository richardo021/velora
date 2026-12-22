import 'dart:io';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/core/widgets.dart';
import 'package:money_app/home/balance_hero.dart';
import 'package:money_app/home/card_deck.dart';
import 'package:money_app/main.dart';

import 'fake_phone.dart';
import 'helpers.dart';

/// Waktu sekarang di dalam tes. Boleh diubah, misalnya untuk melewati tengah
/// malam.
late DateTime now;
late Store store;
late FakePhone phone;

/// Foto struk di HP tiruan.
late File photo;

const struk = '''
  INDOMARET
  INDOMIE GRG 85G 3 3100 9,300
  AQUA 600ML 2 3500 7,000
  TOTAL : 16,300
''';

/// Menyiapkan catatan kosong dan HP tiruan sebelum tiap tes.
void setUpApp() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUpAll(() async {
    await (FontLoader(
      'Lexend',
    )..addFont(rootBundle.load('assets/fonts/Lexend.ttf'))).load();
  });
  setUp(() {
    dir = Directory.systemTemp.createTempSync('finscan');
    photo = File('${dir.path}/struk.jpg')..writeAsStringSync('foto');
    now = DateTime(2026, 12, 20, 14, 30);
    store = newStore(now: () => now);
    phone = FakePhone()
      ..photo = photo.path
      ..printed = struk;
  });
  tearDown(() {
    store.db.close();
    dir.deleteSync(recursive: true);
  });
}

/// Menampilkan kartu akun di beranda selama satu tes.
void showCards() {
  showsCardsOnHome = true;
  addTearDown(() => showsCardsOnHome = false);
}

/// Salah satu menu bawah. Namanya tidak tertulis, jadi
/// dicari lewat keterangan yang tampil saat ditekan lama.
Finder menu(String name) => find.byWidgetPredicate(
  (widget) => widget is Tooltip && widget.message == name,
);

/// Tulisan di kartu saldo beranda.
Finder onHero(String text) =>
    find.descendant(of: find.byType(BalanceHero), matching: find.text(text));

/// Tombol mata di beranda, atau di daftar akun bila itu yang terbuka.
final hideButton = find.byTooltip('Sembunyikan saldo');
final showButton = find.byTooltip('Tampilkan saldo');

extension AppTester on WidgetTester {
  Future<void> openApp({
    Size size = const Size(411, 891),
    double systemText = 1,
    Brightness brightness = Brightness.light,
  }) async {
    view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    platformDispatcher
      ..textScaleFactorTestValue = systemText
      ..platformBrightnessTestValue = brightness;
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearAllTestValues);
    await pumpWidget(VeloraApp(store: store, phone: phone));
    await pumpAndSettle();
  }

  /// Yang tengahnya terlihat dan bisa disentuh. Isi [Pressable] tertutup lapisan
  /// sentuhnya sendiri, dan itu tetap terhitung.
  List<Element> touchable(Finder target) => [
    for (final element in target.evaluate())
      if (_reaches(element)) element,
  ];

  bool _reaches(Element element) {
    final box = element.renderObject! as RenderBox;
    final hits = HitTestResult();
    binding.hitTestInView(
      hits,
      box.localToGlobal(box.size.center(Offset.zero)),
      view.viewId,
    );
    if (hits.path.any((hit) => hit.target == box)) return true;
    final pressable = element.findAncestorStateOfType<State<Pressable>>();
    final around = pressable?.context.findRenderObject();
    final targets = hits.path.map((hit) => hit.target);
    RenderObject? at = targets.whereType<RenderBox>().firstOrNull;
    for (; at != null; at = at.parent) {
      if (at == around) return true;
    }
    return false;
  }

  /// Menggulir dari atas sampai [target] bisa ditekan.
  Future<void> reveal(Finder target) async {
    if (touchable(target).isNotEmpty) return;
    final page = find.byType(Scrollable).hitTestable().first;
    final position = state<ScrollableState>(page).position;
    for (var at = 0.0; touchable(target).isEmpty; at += 150) {
      if (at > position.maxScrollExtent + 150) fail('Tidak ada: $target');
      position.jumpTo(min(at, position.maxScrollExtent));
      await pumpAndSettle();
    }
  }

  /// Menekan [target] yang paling atas di layar.
  Future<void> touch(Finder target) async {
    await reveal(target);
    final box = touchable(target).last.renderObject! as RenderBox;
    await tapAt(box.localToGlobal(box.size.center(Offset.zero)));
    await pumpAndSettle();
  }

  Future<void> tapText(String text) => touch(find.text(text));

  Future<void> openMenu(String name) => touch(menu(name));

  /// Daftar akun, lewat kartu saldo.
  Future<void> openAccounts() => touch(onHero('Saldo'));

  Future<void> fill(String label, String value) async {
    final field = find.widgetWithText(TextField, label);
    await reveal(field);
    await enterText(field, value);
    await pumpAndSettle();
  }

  Future<void> goBack() async {
    await binding.handlePopRoute();
    await pumpAndSettle();
  }

  /// Aplikasi ditinggal selama [time], lalu dibuka lagi.
  Future<void> leaveFor(Duration time) async {
    // Urutan yang dikirim Android.
    const leaving = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    leaving.forEach(binding.handleAppLifecycleStateChanged);
    now = now.add(time);
    const returning = [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ];
    returning.forEach(binding.handleAppLifecycleStateChanged);
    await pumpAndSettle();
  }

  /// Warna tiap titik di layar: merah, hijau, biru, dan kepekatannya.
  Future<ByteData> pixels() async => (await runAsync(() async {
    final layer = binding.renderViews.single.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & view.physicalSize);
    final data = await image.toByteData();
    image.dispose();
    return data;
  }))!;

  /// Menunggu kabar di bawah layar hilang, karena menutupi tombol terakhir.
  Future<void> waitForNewsToGo() async {
    await pump(const Duration(seconds: 7));
    await pumpAndSettle();
  }

  Future<void> typePin(String pin) async {
    for (final digit in pin.split('')) {
      await tap(find.text(digit).hitTestable());
      await pump();
    }
    await pumpAndSettle(const Duration(milliseconds: 100));
  }
}
