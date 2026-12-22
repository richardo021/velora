import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/fields.dart';
import 'package:money_app/core/money.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/core/words.dart';
import 'package:money_app/home/card_deck.dart';
import 'package:money_app/settings/lock.dart';

import 'app_tester.dart';
import 'helpers.dart';
import 'sample.dart';

/// Memeriksa yang terlihat sekarang dan mengembalikan masalahnya.
typedef Check = Future<Iterable<String>> Function();

extension on WidgetTester {
  String t(String id, String en) => store.t(id, en);

  /// Membuka semua halaman dan menjalankan [check] di tiap bagian layarnya.
  /// Setelah [showCards], hanya beranda. Hasilnya adalah semua masalah beserta
  /// halamannya.
  Future<Set<String>> problemsEverywhere(Check check, {int times = 1}) async {
    final problems = <String>{};

    /// Dari atas sampai bawah.
    Future<void> look(String page) async {
      // Kalender juga bisa digulir, tetapi ke samping.
      final position =
          stateList<ScrollableState>(find.byType(Scrollable).hitTestable())
              .map((s) => s.position)
              .where((p) => p.axis == Axis.vertical)
              .firstOrNull;
      for (var at = 0.0; ; at += position.viewportDimension * 0.7) {
        position?.jumpTo(min(at, position.maxScrollExtent));
        await pumpAndSettle();
        problems.addAll([for (final p in await check()) '$page: $p']);
        if (position == null || at >= position.maxScrollExtent) return;
      }
    }

    /// Membuka [name], menjalankan [inside], lalu kembali.
    Future<void> visit(String name, [Future<void> Function()? inside]) async {
      // Tombol yang hanya bergambar dikenali dari nama yang dibacakan.
      final image = find.byTooltip(name);
      await touch(image.evaluate().isEmpty ? find.text(name) : image);
      await look(name);
      await inside?.call();
      await goBack();
      final question = t('Keluar tanpa menyimpan?', 'Leave without saving?');
      if (find.text(question).evaluate().isEmpty) return;
      await look('$name, keluar');
      await tapText(t('Keluar', 'Leave'));
    }

    /// Formulir yang disimpan tanpa diisi, supaya semua penjelasannya tampil.
    Future<void> visitForm(String name, [Future<void> Function()? inside]) =>
        visit(name, () async {
          await tapText(t('Simpan', 'Save'));
          await look('$name, belum diisi');
          await inside?.call();
        });

    /// Pertanyaan sebelum menghapus.
    Future<void> askDelete(String name) async {
      await tapText(name);
      await look(name);
      await tapText(t('Batal', 'Cancel'));
    }

    Future<void> plans([Future<void> Function()? inside]) async {
      await openMenu(t('Rencana', 'Plans'));
      await look('Rencana');
      await inside?.call();
    }

    Future<void> seeHome() async {
      await look('Beranda');
      await touch(find.byTooltip(t('Sembunyikan saldo', 'Hide balance')));
      await look('Beranda, saldo disembunyikan');
      await touch(find.byTooltip(t('Tampilkan saldo', 'Show balance')));
    }

    if (showsCardsOnHome) {
      fillApp(store, times: times);
      await pumpAndSettle();
      await seeHome();
      return problems;
    }

    // Pengguna baru.
    phone.allowsNotifications = false;
    await look('Beranda kosong');
    await openMenu(t('Riwayat', 'History'));
    await look('Riwayat kosong');
    await plans(() async {
      await visit(t('Anggaran', 'Budgets'));
      await visit(t('Tabungan', 'Savings'));
      await visit(t('Utang dan piutang', 'Debts'));
      await visit(t('Transaksi rutin', 'Recurring'));
    });
    await openMenu(t('Laporan', 'Reports'));
    await look('Laporan kosong');

    fillApp(store, times: times);
    await openMenu(t('Beranda', 'Home'));
    await seeHome();
    await visit(t('Kesehatan keuangan', 'Financial health'));

    await openMenu(t('Riwayat', 'History'));
    await look('Riwayat');
    await visitForm(t('Catat', 'Add record'), () async {
      await visit(t('Tanggal', 'Date'));
      await visit(t('Dibayar dari', 'Paid from'));
      await visit(t('Cara bayar', 'Paid with'));
      await tapText(t('Pemasukan', 'Income'));
      await look('Catat pemasukan');
      await tapText('Transfer');
      await tapText(t('Simpan', 'Save'));
      await look('Catat transfer');
    });
    await visit(
      'Cicilan motor',
      () => askDelete(t('Hapus catatan', 'Delete record')),
    );

    await plans(() async {
      await visit(t('Anggaran', 'Budgets'), () async {
        await visitForm(t('Tambah anggaran', 'Add budget'));
        await visit(
          t('Anggaran Makanan bulan ini', "This month's Food budget"),
          () => askDelete(t('Hapus anggaran', 'Delete budget')),
        );
      });
      await visit(t('Tabungan', 'Savings'), () async {
        await visitForm(t('Tambah target', 'Add goal'));
        await visit(
          'Laptop',
          () => askDelete(t('Hapus target', 'Delete goal')),
        );
        await visitForm(t('Menabung', 'Save money'));
      });
      await visit(t('Utang dan piutang', 'Debts'), () async {
        await visitForm(t('Tambah', 'Add'));
        await visit('Budi Santoso', () async {
          await visit(t('Bayar utang', 'Make a payment'));
          await visit(t('Ubah', 'Edit'));
          await askDelete(t('Hapus catatan', 'Delete record'));
        });
      });
      await visit(t('Transaksi rutin', 'Recurring'), () async {
        await visitForm(t('Tambah', 'Add'));
        await visit('Gaji', () => askDelete(t('Hapus', 'Delete')));
      });
    });

    await openMenu(t('Laporan', 'Reports'));
    for (final period in [
      t('Bulan', 'Month'),
      t('Hari', 'Day'),
      t('Minggu', 'Week'),
      t('Tahun', 'Year'),
    ]) {
      await tapText(period);
      await look('Laporan per $period');
      await visit(t('Transportasi', 'Transport'));
    }
    // Setahun: beberapa bulan, masing-masing dengan judulnya.
    await visit(t('Makanan', 'Food'));

    await openMenu(t('Setelan', 'Settings'));
    await look('Setelan');
    await visit(t('Akun dan saldo', 'Accounts'), () async {
      await visitForm(t('Tambah akun', 'Add account'));
      final gopay = store.accounts.firstWhere((a) => a.name == 'GoPay');
      await visit(rupiah(gopay.balance), () async {
        await tapText(t('Hapus akun', 'Delete account'));
        await look('Pindahkan uangnya');
        await askDelete('Mandiri');
      });
    });
    await visit(t('Kategori', 'Categories'), () async {
      await visitForm(t('Tambah kategori', 'Add category'));
      await visit(
        t('Makanan', 'Food'),
        () => askDelete(t('Hapus kategori', 'Delete category')),
      );
      await tapText(t('Pemasukan', 'Income'));
      await look('Kategori pemasukan');
    });
    await visit(t('Ukuran tulisan', 'Text size'));
    await visit(t('Tema', 'Theme'));
    await visit(t('Bahasa', 'Language'));
    phone
      ..screenLock = false
      ..fingerprint = true;
    await visit(
      t('Kunci aplikasi', 'App lock'),
      () => visit(t('Kunci dengan PIN', 'Lock with a PIN')),
    );
    phone.picked = Uint8List(3);
    await visit(t('Cadangan', 'Backup'), () async {
      await tapText(t('Pulihkan dari cadangan', 'Restore a backup'));
      await look('Ganti semua catatan');
      await tapText(t('Ganti', 'Replace'));
      await look('Cadangan rusak');
    });

    await openMenu(t('Beranda', 'Home'));
    await visit(t('Scan struk', 'Scan receipt'), () async {
      phone.printed = 'Selamat pagi';
      await tapText(t('Ambil foto', 'Take a photo'));
      await look('Struk belum terbaca');
      phone.printed = struk.replaceAll('16,300', '46,300');
      photo.writeAsStringSync('foto');
      await tapText(t('Ambil foto', 'Take a photo'));
      await look('Periksa struk');
      for (final line in [
        t('Toko', 'Store'),
        'Aqua 600ML',
        t('Diskon', 'Discount'),
        t('Pajak dan layanan', 'Tax and service'),
      ]) {
        await visit(line);
      }
      await goBack();
      await look('Keluar tanpa menyimpan');
      await tapText(t('Keluar', 'Leave'));
    });
    await visit(
      'Toko Serba Ada Makmur Sentosa',
      () => askDelete(t('Hapus catatan', 'Delete record')),
    );

    store
      ..setPin('123456')
      ..set('biometrics', 'on');
    phone.isOwner = false;
    await leaveFor(const Duration(minutes: 2));
    await look('Terkunci');
    for (var i = 0; i < 5; i++) {
      await typePin('000000');
    }
    await tapText(t('Lupa PIN?', 'Forgot PIN?'));
    await look('Terkunci, banyak salah');
    return problems;
  }
}

/// Kata atau jumlah uang. Yang bertanda hubung boleh terpisah di tandanya.
final _word = RegExp(r'[+-]?Rp[\d.]+|[^\s-]+');

/// Tulisan yang terpotong, melebihi tempatnya, atau terbelah di tengah kata.
/// Jumlah uang yang terbelah mudah salah dibaca.
Iterable<String> _unreadable(WidgetTester tester) sync* {
  if (tester.takeException() case final error?) {
    yield '$error'.split('\n').first;
  }
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    final words = text.text.toPlainText();
    final font = text.text.style?.fontFamily;
    if (font != 'Lexend' && font != 'MaterialIcons') {
      yield 'huruf $font di "$words"';
    }
    if (text.didExceedMaxLines ||
        text.size.height + 0.5 < text.getMinIntrinsicHeight(text.size.width)) {
      yield 'terpotong "$words"';
    }
    for (final word in _word.allMatches(words)) {
      final lines = {
        for (final box in text.getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
          // Setinggi barisnya, karena "Rp" bisa lebih kecil dari angkanya.
          boxHeightStyle: BoxHeightStyle.max,
        ))
          box.top.round(),
      };
      if (lines.length > 1) yield 'terbelah "${word[0]}" di "$words"';
    }
  }
  for (final field in tester.renderObjectList<RenderEditable>(
    find.byElementPredicate((e) => e.renderObject is RenderEditable),
  )) {
    final typed = field.text!.toPlainText();
    if (field.maxScrollExtent > 0 && parseQty(typed) != null) {
      yield 'tidak muat "$typed"';
    }
  }
}

/// Yang terlalu kecil untuk ditekan, tidak bernama, kurang kontras, atau
/// uangnya salah diucapkan pembaca layar.
Future<List<String>> _hardToUse(WidgetTester tester) async {
  // Dibuat baru di tiap bagian layar: setelah digulir, Flutter kadang masih
  // menyimpan ukuran dari posisi sebelumnya.
  final semantics = tester.ensureSemantics();
  await tester.pump();
  final problems = <String>[];
  final unnamed = await labeledTapTargetGuideline.evaluate(tester);
  if (!unnamed.passed) problems.add(unnamed.reason!);

  bool listen(SemanticsNode node) {
    final said = '${node.label} ${node.value} ${node.hint}';
    if (said.contains('Rp')) problems.add('diucapkan "$said"');
    if (_tapArea(node) case final area? when area.shortestSide < 47.99) {
      problems.add('tombol ${area.width}×${area.height} "$said"');
    }
    node.visitChildren(listen);
    return true;
  }

  final view = tester.binding.renderViews.single;
  listen(view.owner!.semanticsOwner!.rootSemanticsNode!);

  // Dibaca dari gambar layarnya, supaya tulisan di atas kartu, cahaya, dan
  // baris yang diucapkan sebagai satu tombol ikut diperiksa.
  final size = tester.view.physicalSize;
  final pixels = await tester.pixels();
  for (final element in tester.touchable(find.byType(RichText))) {
    final text = element.renderObject! as RenderParagraph;
    final style = text.text.style!;
    final ink = style.color!;
    // Material memakai warna sesamar ini untuk yang sedang tidak bisa dipakai.
    if (ink.a < 0.5) continue;
    final area = (text.localToGlobal(Offset.zero) & text.size).intersect(
      Offset.zero & size,
    );
    final contrasts = <double>[
      for (var y = area.top.ceil(); y < area.bottom.floor(); y += 2)
        for (var x = area.left.ceil(); x < area.right.floor(); x += 2)
          _contrast(ink, pixels, (y * size.width.toInt() + x) * 4),
    ]..sort();
    // Yang paling tidak mirip warna tulisannya adalah latarnya.
    final contrast = contrasts[contrasts.length * 7 ~/ 10];
    final height = text.textScaler.scale(style.fontSize!);
    final bold = (style.fontWeight ?? FontWeight.normal).value >= 700;
    final large =
        height >= 24 ||
        bold && height >= 18.5 ||
        style.fontFamily == 'MaterialIcons';
    if (contrast < (large ? 3 : 4.5)) {
      problems.add(
        'kontras ${contrast.toStringAsFixed(1)} di '
        '"${text.text.toPlainText()}"',
      );
    }
  }
  semantics.dispose();
  return problems;
}

/// Luas [node] yang bisa ditekan, atau null bila bukan tombol atau sedang
/// terpotong tepi daftarnya. androidTapTargetGuideline tidak mengenali yang
/// terpotong bila daftarnya tidak mulai dari tepi atas layar. Yang mengintip di
/// tepi kanan atau kiri lebarnya belum utuh, jadi hanya tingginya yang dihitung.
Size? _tapArea(SemanticsNode node) {
  if (node.isMergedIntoParent ||
      node.flagsCollection.isHidden ||
      !node.getSemanticsData().hasAction(SemanticsAction.tap)) {
    return null;
  }
  var area = node.rect;
  var peeking = false;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at != node && at.flagsCollection.hasImplicitScrolling) {
      if (area.top <= at.rect.top || area.bottom >= at.rect.bottom) return null;
      peeking |= area.left <= at.rect.left || area.right >= at.rect.right;
    }
    if (at.transform case final moved?) {
      area = MatrixUtils.transformRect(moved, area);
    }
  }
  return peeking ? Size(double.infinity, area.height) : area.size;
}

/// Terang tiap nilai warna, dihitung sekali karena dipakai jutaan kali.
final _linear = [
  for (var i = 0; i < 256; i++) Color.fromARGB(255, i, i, i).computeLuminance(),
];

/// Kontras tulisan berwarna [ink], yang mungkin tembus pandang, dengan satu
/// titik latar.
double _contrast(Color ink, ByteData pixels, int at) {
  var back = 0.0, front = 0.0;
  for (final (i, share, color) in [
    (0, 0.2126, ink.r),
    (1, 0.7152, ink.g),
    (2, 0.0722, ink.b),
  ]) {
    final behind = pixels.getUint8(at + i);
    back += share * _linear[behind];
    front +=
        share * _linear[(color * 255 * ink.a + behind * (1 - ink.a)).round()];
  }
  return (max(back, front) + 0.05) / (min(back, front) + 0.05);
}

/// Semua halaman di tiap tema, ukuran layar, dan bahasa.
void checkPages() {
  for (final brightness in Brightness.values) {
    testWidgets('mudah ditekan, dilihat, dan didengar: ${brightness.name}', (
      tester,
    ) async {
      await tester.openApp(brightness: brightness);
      final problems = await tester.problemsEverywhere(
        () => _hardToUse(tester),
      );
      expect(problems.join('\n'), isEmpty);
    }, semanticsEnabled: false);
  }

  testWidgets('uang miliaran tidak mendesak tulisan lain', (tester) async {
    await tester.openApp();
    final problems = await tester.problemsEverywhere(
      () async => _unreadable(tester),
      times: 1000,
    );
    expect(problems.join('\n'), isEmpty);
  });

  for (final language in Language.values) {
    for (final (name, size, systemText) in [
      ('HP kecil, tulisan terbesar', const Size(320, 568), 2.0),
      ('HP biasa', const Size(411, 891), 1.0),
      ('layar mendatar', const Size(891, 411), 1.3),
      ('tablet', const Size(800, 1280), 1.0),
    ]) {
      testWidgets('semua tulisan utuh: $name, ${language.name}', (
        tester,
      ) async {
        store.set('language', language.name);
        await tester.openApp(size: size, systemText: systemText);
        final problems = await tester.problemsEverywhere(
          () async => _unreadable(tester),
        );
        expect(problems.join('\n'), isEmpty);
      });
    }
  }
}

void main() {
  setUpApp();

  testWidgets('kabar penting langsung diucapkan pembaca layar', (tester) async {
    store.setBalance(store.cash, 100000);
    final semantics = tester.ensureSemantics();
    // Android hanya mengucapkannya bila tanda dan tulisannya di satu simpul.
    void expectSpoken(String text) {
      final node = tester.getSemantics(find.textContaining(text));
      expect(node.label, contains(text));
      expect(node, isSemantics(isLiveRegion: true));
    }

    phone.printed = 'Selamat pagi';
    await tester.openApp();
    await tester.tapText('Scan struk');
    await tester.tapText('Ambil foto');
    expectSpoken('Struk belum terbaca');
    photo.writeAsStringSync('foto');
    phone.printed = struk;
    await tester.tapText('Ambil foto');
    expectSpoken('Struk berhasil dibaca');
    await tester.tapText('Simpan');
    expectSpoken('tersimpan');

    await tester.openMenu('Laporan');
    expectSpoken('Desember 2026');

    store.setPin('123456');
    await tester.leaveFor(const Duration(minutes: 2));
    await tester.typePin('000000');
    expectSpoken('PIN salah');
    semantics.dispose();
  });

  testWidgets('kalender utuh di bulan yang namanya terpanjang', (tester) async {
    for (final (date, note) in [
      (DateTime(2026, 9, 24), 'September'),
      (DateTime(2026, 11, 11), 'November'),
    ]) {
      store.spend(5000, date: date, note: note);
    }
    for (final language in Language.values) {
      store.set('language', language.name);
      await tester.openApp(size: const Size(320, 568), systemText: 2);
      for (final note in ['September', 'November']) {
        await tester.tapText(note);
        await tester.tapText(tester.t('Tanggal', 'Date'));
        expect(find.byType(CalendarDatePicker), findsOne);
        expect(_unreadable(tester), isEmpty);
        await tester.tapText(tester.t('Batal', 'Cancel'));
        await tester.goBack();
      }
    }
  });

  testWidgets('kalender utuh di semua bentuk layar', (tester) async {
    for (final (size, systemText) in const [
      (Size(320, 568), 1.0),
      (Size(360, 640), 1.3),
      (Size(411, 891), 1.3),
      (Size(568, 320), 1.0),
      (Size(640, 360), 2.0),
      (Size(891, 411), 1.3),
      (Size(1280, 800), 1.3),
    ]) {
      for (final language in Language.values) {
        store.set('language', language.name);
        await tester.openApp(size: size, systemText: systemText);
        final title = tester.t('Tanggal berikutnya', 'Date borrowed');
        final picked = pickDate(
          tester.element(find.byType(Scaffold).first),
          title: title,
          initial: DateTime(2026, 9, 30),
        );
        await tester.pumpAndSettle();
        final reason = '$size, $systemText, ${language.name}';
        expect(_unreadable(tester), isEmpty, reason: reason);
        // Pembaca layar menyebut judul dan hari terpilih sebagai satu bagian
        // kecil, bukan sebesar seluruh jendela.
        final heading = tester.getSemantics(find.text(title).last);
        final chosen = tester.t('Rab, 30 Sep', 'Wed, Sep 30');
        expect(heading.label, '$title\n$chosen', reason: reason);
        final month = tester.getSize(find.byType(CalendarDatePicker));
        expect(heading.rect.height, lessThan(month.height), reason: reason);
        for (final day in ['1', '29', title]) {
          final place = tester.getRect(find.text(day).last);
          expect((Offset.zero & size).contains(place.topLeft), isTrue);
          expect((Offset.zero & size).contains(place.bottomRight), isTrue);
        }
        await tester.tapText('29');
        await tester.tapText(tester.t('Pilih', 'Choose'));
        expect(await picked, DateTime(2026, 9, 29), reason: reason);
      }
    }
  });

  testWidgets('judul dan tombol di sampingnya tidak berdempetan', (
    tester,
  ) async {
    store.spend(5000);
    await tester.openApp();
    for (final size in TextSize.values) {
      store.set('textSize', size.name);
      await tester.pumpAndSettle();
      await tester.reveal(find.text('Lihat semua'));
      final title = tester.getRect(find.text('Transaksi terakhir'));
      final button = tester.getRect(find.text('Lihat semua'));
      final sameRow = button.top < title.bottom;
      expect(!sameRow || button.left - title.right >= 12, isTrue);
    }
  });

  testWidgets('tombol terbawah tidak tertutup tombol navigasi HP', (
    tester,
  ) async {
    const size = Size(360, 480);
    const buttons = 48.0;
    tester.view
      ..padding = const FakeViewPadding(bottom: buttons)
      ..viewPadding = const FakeViewPadding(bottom: buttons);
    fillApp(store);
    await tester.openApp(size: size);

    /// Menggulir yang paling atas sampai habis, lalu melihat tombol [last].
    Future<void> expectClear(String last, [Finder? button]) async {
      final target = button ?? find.text(last);
      for (final list in tester.stateList<ScrollableState>(
        find.byType(Scrollable).hitTestable(),
      )) {
        if (list.position.axis != Axis.vertical) continue;
        list.position.jumpTo(list.position.maxScrollExtent);
      }
      await tester.pumpAndSettle();
      expect(tester.touchable(target), isNotEmpty, reason: last);
      expect(
        tester.getRect(target.last).bottom,
        lessThanOrEqualTo(size.height - buttons - 12),
        reason: last,
      );
    }

    await expectClear('Beranda', menu('Beranda'));
    await tester.tapText('Toko Serba Ada Makmur Sentosa');
    await expectClear('Simpan');
    await tester.tapText('Gula');
    await expectClear('Hapus barang');
    await tester.goBack();
    await tester.tapText('Dibayar dari');
    await expectClear('Tambah akun');
    await tester.goBack();
    await tester.goBack();
    await tester.openMenu('Rencana');
    await tester.tapText('Anggaran');
    await expectClear('Tambah anggaran');
    await tester.goBack();
    await tester.openMenu('Setelan');
    await tester.tapText('Cadangan');
    await expectClear('Pulihkan dari cadangan');
  });

  checkPages();
  group('dengan kartu akun di beranda:', () {
    setUp(showCards);
    checkPages();
  });
}
