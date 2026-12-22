import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/core/icons.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/debts/debt_page.dart';
import 'package:money_app/reports/expense_pie.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/scan/receipt_page.dart';
import 'package:money_app/transactions/category.dart';
import 'package:money_app/transactions/history_page.dart';
import 'package:money_app/transactions/transaction.dart';
import 'package:money_app/transactions/transaction_list.dart';
import 'package:money_app/transactions/transaction_page.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Finder inTotals(String text) =>
      find.descendant(of: find.byType(FlowLines), matching: find.text(text));

  Finder inPie(Finder what) =>
      find.descendant(of: find.byType(ExpensePie), matching: what);

  /// Nama dan bagian tiap potongan, yang tertulis setelah judulnya.
  List<String?> parts(WidgetTester tester) => [
    for (final text
        in tester.widgetList<Text>(inPie(find.byType(Text))).skip(1))
      text.data,
  ];

  final circle = inPie(
    find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null),
  );

  testWidgets('riwayat dibaca sebulan demi sebulan', (tester) async {
    store
      ..earn(900000)
      ..spend(25000, note: 'Bakso')
      ..spend(40000, date: DateTime(2026, 12, 3), note: 'Bensin')
      ..spend(7000, date: DateTime(2026, 11, 30), note: 'Parkir');
    await tester.openApp();
    await tester.openMenu('Riwayat');
    expect(find.text('Desember 2026'), findsOne);
    expect(find.text('Minggu, 20 Desember'), findsOne);
    expect(find.text('Kamis, 3 Desember'), findsOne);
    expect(inTotals('Rp900.000'), findsOne);
    expect(inTotals('Rp65.000'), findsOne);
    expect(find.text('+Rp900.000'), findsOne);
    expect(find.text('-Rp25.000'), findsOne);
    expect(find.text('Parkir'), findsNothing);
    // Belum ada bulan sesudah bulan ini.
    final next = find.ancestor(
      of: find.byTooltip('Berikutnya'),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(next).onPressed, isNull);

    await tester.tap(find.byTooltip('Sebelumnya'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOne);
    expect(find.text('Parkir'), findsOne);
    expect(inTotals('Rp7.000'), findsOne);
    expect(find.text('Bakso'), findsNothing);

    await tester.tap(find.byTooltip('Sebelumnya'));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada transaksi di Oktober 2026.'), findsOne);

    await tester.tap(find.byTooltip('Berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Parkir'), findsOne);
  });

  testWidgets('uang yang berpindah akun bukan pemasukan atau pengeluaran', (
    tester,
  ) async {
    store.move(150000, store.cash, store.bank);
    await tester.openApp();
    await tester.openMenu('Riwayat');
    expect(find.text('Uang Tunai ke BCA'), findsOne);
    expect(find.text('Rp150.000'), findsOne);
    expect(inTotals('Rp0'), findsNWidgets(2));
  });

  testWidgets('tiap catatan terbuka di halaman yang sesuai', (tester) async {
    store
      ..spend(25000, note: 'Bakso')
      ..saveDebt(
        Debt(
          person: 'Budi',
          amount: 500000,
          date: today,
          accountId: store.cash,
        ),
      )
      ..saveTransaction(
        Transaction(
          kind: Kind.expense,
          amount: 9000,
          date: today,
          fromId: store.cash,
          categoryId: store.categoryId('shopping'),
          note: 'Warung Ani',
        ),
        items: const [ReceiptItem(name: 'Gula', price: 9000)],
      );
    await tester.openApp();
    await tester.openMenu('Riwayat');
    for (final (title, page) in [
      ('Bakso', TransactionPage),
      ('Pinjam uang, Budi', DebtPage),
      ('Warung Ani', ReceiptPage),
    ]) {
      await tester.tapText(title);
      expect(find.byType(page), findsOne, reason: title);
      await tester.goBack();
    }
  });

  testWidgets('catatan baru dari riwayat langsung muncul di harinya', (
    tester,
  ) async {
    store.setBalance(store.cash, 100000);
    await tester.openApp();
    await tester.openMenu('Riwayat');
    expect(find.text('Catat'), findsNothing);
    await tester.touch(find.byTooltip('Catat'));
    await tester.fill('Jumlah', '15000');
    await tester.tapText('Transportasi');
    await tester.tapText('Simpan');
    expect(find.text('Minggu, 20 Desember'), findsOne);
    expect(find.text('-Rp15.000'), findsOne);
    expect(
      find.descendant(
        of: find.byType(TransactionList),
        matching: find.text('Transportasi'),
      ),
      findsOne,
    );
    expect(parts(tester), ['Transportasi', '100%']);
  });

  testWidgets('pengeluaran sebulan dibagi per kategori, dan ikut berganti '
      'bulan', (tester) async {
    store
      ..earn(900000)
      ..spend(50000)
      ..spend(20000, category: 'bills')
      ..spend(30000, category: 'transport')
      ..spend(7000, date: DateTime(2026, 11, 30), category: 'fun');
    final semantics = tester.ensureSemantics();
    await tester.openApp();
    await tester.openMenu('Riwayat');
    expect(inPie(find.text('Pengeluaran per kategori')), findsOne);
    expect(parts(tester), [
      ...['Makanan', '50%', 'Transportasi', '30%', 'Tagihan', '20%'],
    ]);
    expect(find.semantics.byLabel('Transportasi\n30%'), findsOne);

    await tester.tap(find.byTooltip('Sebelumnya'));
    await tester.pumpAndSettle();
    expect(parts(tester), ['Hiburan', '100%']);
    semantics.dispose();
  });

  testWidgets('potongan lingkarannya sebesar bagian kategorinya', (
    tester,
  ) async {
    store
      ..spend(50000)
      ..spend(30000, category: 'transport')
      ..spend(20000, category: 'bills');
    await tester.openApp();
    await tester.openMenu('Riwayat');
    final pie = tester.getRect(circle);
    final pixels = await tester.pixels();
    int colorAt(Offset at) =>
        pixels.getUint32((at.dy.round() * 411 + at.dx.round()) * 4);

    final shades = <int>[];
    for (final icon in ['food', 'transport', 'bills']) {
      final both = inPie(find.byIcon(categoryIcon(icon)));
      // Di lingkaran dan di daftarnya, gambarnya di atas warna yang sama.
      final [onPie, inList] = [
        for (var i = 0; i < 2; i++) colorAt(tester.getRect(both.at(i)).topLeft),
      ];
      expect(onPie, inList, reason: icon);
      shades.add(onPie);
    }

    final painted = [0, 0, 0];
    for (var y = pie.top; y < pie.bottom; y++) {
      for (var x = pie.left; x < pie.right; x++) {
        final part = shades.indexOf(colorAt(Offset(x, y)));
        if (part >= 0) painted[part]++;
      }
    }
    final all = painted.reduce((a, b) => a + b);
    expect(all, greaterThan(0.85 * pi * pow(pie.width / 2, 2)));
    for (final (part, share) in [0.5, 0.3, 0.2].indexed) {
      expect(painted[part] / all, closeTo(share, 0.03));
    }
    // Dari atas, searah jarum jam.
    expect(colorAt(pie.topCenter + const Offset(10, 10)), shades.first);
    expect(colorAt(pie.topCenter + const Offset(-10, 10)), shades.last);
  });

  testWidgets('nama kategori yang panjang tidak terbelah, dan semua persennya '
      'segaris', (tester) async {
    store
      ..saveCategory(const Category(name: 'Perlengkapan', icon: 'home'))
      ..saveCategory(const Category(name: 'Belanja bulanan', icon: 'child'))
      ..spend(50000)
      ..spend(30000, category: 'home')
      ..spend(20000, category: 'child');
    for (final width in [320.0, 360.0, 411.0]) {
      await tester.openApp(size: Size(width, 891));
      await tester.openMenu('Riwayat');
      Rect place(String text) => tester.getRect(inPie(find.text(text)));
      expect(place('Perlengkapan').height, place('Makanan').height);
      final percents = [
        for (final n in [50, 30, 20]) place('$n%').right,
      ];
      expect(percents.toSet(), hasLength(1), reason: '$width');

      final pie = tester.getRect(circle);
      expect(pie.width, greaterThanOrEqualTo(88));
      final list = place('Makanan').expandToInclude(place('20%'));
      expect(pie.overlaps(list), isFalse, reason: '$width');
    }
  });

  testWidgets('enam kategori tampil semua, lebih dari itu yang kecil '
      'digabung', (tester) async {
    for (final (category, amount) in [
      ('food', 400000),
      ('transport', 300000),
      ('shopping', 200000),
      ('bills', 60000),
      ('fun', 37000),
      ('health', 3000),
    ]) {
      store.spend(amount, category: category);
    }
    await tester.openApp();
    await tester.openMenu('Riwayat');
    const largest = [
      ...['Makanan', '40%', 'Transportasi', '30%', 'Belanja', '20%'],
      ...['Tagihan', '6%', 'Hiburan', '4%'],
    ];
    expect(parts(tester), [...largest, 'Kesehatan', '<1%']);

    store.spend(9000, category: 'school');
    await tester.pumpAndSettle();
    expect(parts(tester), [...largest, '2 kategori lain', '1%']);
  });

  testWidgets('bulan tanpa pengeluaran tidak punya lingkaran', (tester) async {
    store
      ..earn(900000)
      ..move(150000, store.cash, store.bank);
    await tester.openApp();
    await tester.openMenu('Riwayat');
    expect(find.byType(ExpensePie), findsNothing);
    store.spend(5000);
    await tester.pumpAndSettle();
    expect(find.byType(ExpensePie), findsOne);
  });

  testWidgets('setelah dihapus dari riwayat, jumlahnya ikut berubah', (
    tester,
  ) async {
    store
      ..spend(25000, note: 'Bakso')
      ..spend(40000, note: 'Bensin');
    await tester.openApp();
    await tester.openMenu('Riwayat');
    expect(inTotals('Rp65.000'), findsOne);
    await tester.tapText('Bakso');
    await tester.tapText('Hapus catatan');
    await tester.tapText('Hapus');
    expect(find.text('Bakso'), findsNothing);
    expect(inTotals('Rp40.000'), findsOne);
  });
}
