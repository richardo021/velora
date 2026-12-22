import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/reports/export.dart';
import 'package:money_app/reports/period_chart.dart';
import 'package:money_app/reports/report.dart';
import 'package:money_app/reports/chart_views.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/transactions/transaction.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('hari pertama adalah catatan terlama, termasuk utang', () {
    final store = newStore();
    expect(store.firstDay, isNull);
    store.spend(100, date: DateTime(2026, 11, 5));
    expect(store.firstDay, DateTime(2026, 11, 5));
    store.saveDebt(
      Debt(person: 'Budi', amount: 100, date: DateTime(2026, 3, 9)),
    );
    expect(store.firstDay, DateTime(2026, 3, 9));
  });

  test('arus uang tiap bulan, termasuk bulan yang kosong', () {
    final store = newStore()
      ..earn(1000, date: DateTime(2026, 10, 3))
      ..spend(300, date: DateTime(2026, 12, 1))
      ..earn(50);
    expect(store.flows(Period.month, today, 3), [
      (
        span: spanOf(Period.month, DateTime(2026, 10)),
        income: 1000,
        expense: 0,
      ),
      (span: spanOf(Period.month, DateTime(2026, 11)), income: 0, expense: 0),
      (
        span: spanOf(Period.month, DateTime(2026, 12)),
        income: 50,
        expense: 300,
      ),
    ]);
  });

  test('arus uang harian, mingguan, dan tahunan', () {
    final store = newStore()
      ..spend(1, date: DateTime(2025, 12, 20))
      ..spend(20, date: DateTime(2026, 12, 13))
      ..spend(300);
    List<int> spent(Period period) => [
      for (final f in store.flows(period, today, 2)) f.expense,
    ];
    expect(spent(Period.day), [0, 300]);
    expect(spent(Period.week), [20, 300]);
    expect(spent(Period.year), [1, 320]);
  });

  test('memilih periode lain tidak menggeser grafiknya', () {
    final store = newStore()..spend(1, date: DateTime(2025, 1, 5));
    (DateTime, DateTime, int) window(int back) {
      final (:flows, :selected) = store.flowWindow(Period.month, back, 6);
      return (flows.first.span.start, flows.last.span.start, selected);
    }

    expect(window(0), (DateTime(2026, 7), DateTime(2026, 12), 5));
    expect(window(5), (DateTime(2026, 7), DateTime(2026, 12), 0));
    expect(window(6), (DateTime(2026), DateTime(2026, 6), 5));
    expect(window(8), (DateTime(2026), DateTime(2026, 6), 3));
  });

  group('perubahan pengeluaran', () {
    int? change(Store store, Period period, [int back = 0]) =>
        store.expenseChange(
          period,
          spanOf(period, later(period, spanOf(period, today).start, -back)),
        );

    test('periode yang belum selesai dibandingkan dengan bagian yang sama '
        'panjang', () {
      final store = newStore()
        ..spend(700, date: DateTime(2026, 11, 20))
        ..spend(9000, date: DateTime(2026, 11, 21))
        ..spend(500, date: DateTime(2026, 12));
      expect(change(store, Period.month), -200);
    });

    test('periode yang sudah lewat dibandingkan seluruhnya', () {
      final store = newStore()
        ..spend(100, date: DateTime(2026, 10, 31))
        ..spend(700, date: DateTime(2026, 11, 30));
      expect(change(store, Period.month, 1), 600);
    });

    test('akhir bulan yang lebih panjang tidak memuat bulan ini dua kali', () {
      final store = newStore(now: () => DateTime(2027, 3, 31))
        ..spend(100, date: DateTime(2027, 2, 28))
        ..spend(40, date: DateTime(2027, 3));
      expect(
        store.expenseChange(
          Period.month,
          spanOf(Period.month, DateTime(2027, 3)),
        ),
        -60,
      );
    });

    test('kosong bila sebelumnya belum ada catatan', () {
      final store = newStore()..spend(500, date: DateTime(2026, 12, 2));
      expect(change(store, Period.month), isNull);
      expect(change(newStore(), Period.month), isNull);
      // Ada catatan bulan lalu, tetapi baru setelah tanggal yang sama.
      store.spend(1, date: DateTime(2026, 11, 25));
      expect(change(store, Period.month), isNull);
    });
  });

  test('nama periode memakai kata sehari-hari', () {
    final store = newStore();
    String name(Period period, DateTime day) =>
        store.spanName(period, spanOf(period, day));
    expect(name(Period.day, today), 'Hari ini');
    expect(name(Period.day, DateTime(2026, 12, 18)), '18 Des');
    expect(name(Period.week, today), '14–20 Desember');
    expect(name(Period.week, DateTime(2026, 12, 1)), '30 Nov – 6 Des');
    expect(name(Period.week, DateTime(2025, 12, 20)), '15–21 Desember 2025');
    expect(name(Period.month, today), 'Desember 2026');
    expect(name(Period.year, today), '2026');
    store.set('language', Language.en.name);
    expect(name(Period.month, today), 'December 2026');
  });

  test('nama periode di bawah grafik singkat tetapi tidak menyesatkan', () {
    final store = newStore();
    (String, String) label(Period period, DateTime day) =>
        store.chartLabel(period, spanOf(period, day));
    expect(label(Period.day, today), ('Min', '20'));
    expect(label(Period.week, today), ('14–20', 'Des'));
    // Minggu ini berakhir di bulan lain.
    expect(label(Period.week, DateTime(2026, 12, 1)), ('30–6', 'Des'));
    expect(label(Period.month, today), ('Des', ''));
    expect(label(Period.month, DateTime(2025, 12)), ('Des', '2025'));
    expect(label(Period.year, today), ('2026', ''));
  });

  test('garis grafik di angka yang bulat, paling banyak lima', () {
    for (final (range, step) in [
      (0, 1),
      (4, 1),
      (5, 2),
      (100, 50),
      (4430000, 2000000),
      (15200000, 5000000),
    ]) {
      expect(niceStep(range), step, reason: '$range');
    }
  });

  test('kategori terbesar di atas', () {
    final store = newStore()
      ..spend(100)
      ..spend(500, category: 'bills')
      ..spend(150)
      ..spend(9999, date: DateTime(2026, 11, 1))
      ..earn(7777);
    final top = store.expensesByCategory(spanOf(Period.month, today));
    expect(
      [for (final (:category, :amount) in top) (category.icon, amount)],
      [('bills', 500), ('food', 250)],
    );
  });

  test('transaksi di balik sebuah kategori, yang terbaru lebih dulu', () {
    final store = newStore()
      ..spend(150, note: 'Makan malam')
      ..spend(100, date: DateTime(2026, 12, 1), note: 'Sarapan')
      ..spend(500, category: 'bills')
      ..spend(9999, date: DateTime(2026, 11, 30))
      ..spend(9999, date: DateTime(2027))
      ..earn(7777);
    final month = spanOf(Period.month, today);
    final food = store.categoryExpenses(store.categoryId('food'), month);
    expect([for (final t in food) t.note], ['Makan malam', 'Sarapan']);
    // Jumlahnya sama dengan yang tertulis di laporan.
    for (final (:category, :amount) in store.expensesByCategory(month)) {
      final found = store.categoryExpenses(category.id!, month);
      expect(found.fold(0, (sum, t) => sum + t.amount), amount);
    }
  });

  test('kondisi keuangan menghitung tabungan, piutang, dan utang', () {
    final store = newStore();
    store.saveAccount(store.accounts.single, balance: 1000);
    final goal = store.saveAccount(
      const Account(name: 'Laptop', kind: AccountKind.saving, target: 5000),
    );
    store
      ..earn(500, date: DateTime(2026, 11, 5))
      ..spend(200, date: DateTime(2026, 12, 5))
      ..move(300, store.cash, goal, date: DateTime(2026, 12, 6));
    // Uang pinjaman menambah saldo, tetapi juga menambah kewajiban.
    final debt = store.saveDebt(
      Debt(
        person: 'Budi',
        amount: 400,
        date: DateTime(2026, 12, 7),
        accountId: store.cash,
      ),
    );
    store
      ..payDebt(
        debt,
        amount: 100,
        date: DateTime(2026, 12, 8),
        accountId: store.cash,
      )
      // Piutang lama yang dicatat tanpa mengubah saldo menambah kekayaan.
      ..saveDebt(
        Debt(
          lent: true,
          person: 'Ani',
          amount: 50,
          date: DateTime(2026, 12, 9),
        ),
      );
    expect(store.worthBefore(DateTime(2026, 11)), 1000);
    expect(store.worthBefore(DateTime(2026, 12)), 1500);
    expect(store.worthBefore(DateTime(2026, 12, 9)), 1300);
    expect(store.worthBefore(DateTime(2027)), 1350);
  });

  test('akun yang catatannya kurang dihitung nol, seperti saldonya', () {
    final store = newStore()..earn(1000);
    store.spend(300, from: store.bank);
    expect(store.totalBalance, 1000);
    expect(store.worthBefore(DateTime(2027)), 1000);
  });

  group('CSV', () {
    final month = spanOf(Period.month, today);

    test('satu baris per transaksi, urut tanggal, dengan rincian barang', () {
      final store = newStore();
      store
        ..saveTransaction(
          Transaction(
            kind: Kind.expense,
            amount: 16300,
            date: DateTime(2026, 12, 18),
            fromId: store.cash,
            categoryId: store.categoryId('shopping'),
            method: Method.qris,
            note: 'Indomaret',
          ),
          items: const [
            ReceiptItem(name: 'Indomie', qty: 3, price: 3100),
            ReceiptItem(name: 'Aqua', qty: 2, price: 3500),
          ],
        )
        ..earn(500, date: DateTime(2026, 12, 1), to: store.bank)
        ..move(200, store.bank, store.cash, date: DateTime(2026, 12, 2));
      expect(const LineSplitter().convert(store.csv(month)), [
        '\uFEFF"Tanggal";"Jenis";"Kategori";"Keterangan";"Dari akun";'
            '"Ke akun";"Cara bayar";"Jumlah";"Barang"',
        '"2026-12-01";"Pemasukan";"Gaji";"";"";"BCA";"Tunai";"500";""',
        '"2026-12-02";"Transfer";"";"";"BCA";"Uang Tunai";"";"200";""',
        '"2026-12-18";"Pengeluaran";"Belanja";"Indomaret";"Uang Tunai";"";"QRIS";'
            '"16300";"3 × Indomie, 2 × Aqua"',
      ]);
    });

    test('tulisan bebas tidak merusak kolom atau menjadi rumus', () {
      final store = newStore()
        ..spend(1, note: 'Toko "A"; lantai 2\nkiri')
        ..spend(2, note: '=HYPERLINK("http://x")')
        ..spend(3, note: '+62812');
      final text = store.csv(month);
      expect(text, contains('"Toko ""A""; lantai 2 kiri"'));
      expect(text, contains('"\'=HYPERLINK(""http://x"")"'));
      expect(text, contains('"\'+62812"'));
      expect(const LineSplitter().convert(text), hasLength(4));
    });

    test('bahasa Inggris memakai koma', () {
      final store = newStore()
        ..spend(5)
        ..set('language', Language.en.name);
      expect(
        store.csv(month),
        contains('"2026-12-20","Expense","Food","","Cash","","Cash","5",""'),
      );
    });

    test('pembayaran utang menyebut orangnya', () {
      final store = newStore();
      final id = store.saveDebt(
        Debt(person: 'Budi', amount: 400, date: today, accountId: store.cash),
      );
      store.payDebt(id, amount: 100, date: today, accountId: store.cash);
      final text = store.csv(month);
      expect(text, contains('"Pinjam uang";"";"Budi";"";"Uang Tunai"'));
      expect(text, contains('"Bayar utang";"";"Budi";"Uang Tunai";""'));
    });
  });

  group('PDF', () {
    test('tersusun walau datanya banyak dan tulisannya aneh', () async {
      final store = newStore();
      for (var i = 0; i < 300; i++) {
        store.spend(1000 + i, note: 'Toko $i 🍜 日本 ${'panjang ' * 12}');
      }
      final font = await rootBundle.load('assets/fonts/Lexend.ttf');
      final bytes = await store.pdf(spanOf(Period.month, today), font);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(20000));
    });

    test('dibuat tanpa menahan layar', () async {
      final store = newStore();
      for (var i = 0; i < 500; i++) {
        store.spend(1000 + i, note: 'Toko $i');
      }
      final font = await rootBundle.load('assets/fonts/Lexend.ttf');
      var frames = 0;
      final screen = Timer.periodic(
        const Duration(milliseconds: 16),
        (_) => frames++,
      );
      await store.pdf(spanOf(Period.month, today), font);
      screen.cancel();
      expect(frames, greaterThan(3));
    });

    test('tersusun walau belum ada transaksi', () async {
      final font = await rootBundle.load('assets/fonts/Lexend.ttf');
      final bytes = await newStore().pdf(spanOf(Period.day, today), font);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('baris data tidak tampil seperti judul tabel', () async {
      final store = newStore()..spend(50000);
      final font = await rootBundle.load('assets/fonts/Lexend.ttf');
      final bytes = await store.pdf(spanOf(Period.month, today), font);
      // Tulisan putih hanya untuk judul tabel: Tanggal, Transaksi, Rincian,
      // Jumlah.
      expect('1 1 1 rg'.allMatches(_drawing(bytes)), hasLength(4));
    });
  });
}

/// Perintah menggambar di dalam berkas PDF, yang disimpan terkompresi.
String _drawing(Uint8List pdf) {
  final text = latin1.decode(pdf);
  final found = StringBuffer();
  for (final part in RegExp(r'stream\r?\n').allMatches(text)) {
    final end = text.indexOf('endstream', part.end);
    if (end < 0) continue;
    try {
      found.write(latin1.decode(zlib.decode(pdf.sublist(part.end, end))));
    } on FormatException {
      // Bukan teks terkompresi, misalnya huruf yang disematkan.
    }
  }
  return '$found';
}
