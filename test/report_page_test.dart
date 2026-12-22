import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/widgets.dart';
import 'package:money_app/reports/period_chart.dart';
import 'package:money_app/reports/spending_page.dart';
import 'package:money_app/transactions/transaction.dart';
import 'package:money_app/transactions/transaction_page.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  /// [target] di dalam kartu berjudul [title].
  Finder inside(String title, Finder target) => find.descendant(
    of: find.ancestor(of: find.text(title), matching: find.byType(Panel)),
    matching: target,
  );
  const flow = 'Uang masuk dan keluar';
  const biggest = 'Pengeluaran terbesar';
  const worth = 'Uang Anda dari waktu ke waktu';

  void fill() => store
    ..earn(4000000, date: DateTime(2026, 11, 1), note: 'Gaji November')
    ..spend(900000, date: DateTime(2026, 11, 10), category: 'bills')
    ..earn(5000000, date: DateTime(2026, 12, 1))
    ..spend(150000, date: DateTime(2026, 12, 15))
    ..spend(450000, category: 'shopping')
    ..spend(1000, category: 'transport');

  Future<void> openReport(WidgetTester tester) async {
    await tester.openApp();
    await tester.openMenu('Laporan');
  }

  testWidgets('sebelum ada catatan, dijelaskan kapan grafiknya muncul', (
    tester,
  ) async {
    await openReport(tester);
    expect(find.text('Belum ada laporan'), findsOne);
    expect(find.text('PDF untuk dicetak'), findsNothing);
  });

  testWidgets('bulan ini dan bulan sebelumnya', (tester) async {
    fill();
    await openReport(tester);
    expect(find.text('Desember 2026'), findsWidgets);
    expect(inside(flow, find.text('Rp5.000.000')), findsOne);
    expect(inside(flow, find.text('Rp601.000')), findsOne);
    expect(inside(flow, find.text('Rp4.399.000')), findsOne);
    expect(
      inside(
        flow,
        find.text(
          'Pengeluaran turun Rp299.000 dari waktu yang sama bulan lalu',
        ),
      ),
      findsOne,
    );

    await tester.reveal(find.text(biggest));
    final amounts = [
      for (final name in ['Belanja', 'Makanan', 'Transportasi'])
        tester.getTopLeft(inside(biggest, find.text(name))).dy,
    ];
    expect(amounts, [...amounts]..sort());
    expect(inside(biggest, find.text('75%')), findsOne);
    expect(inside(biggest, find.text('25%')), findsOne);
    expect(inside(biggest, find.text('<1%')), findsOne);

    await tester.touch(find.byTooltip('Sebelumnya'));
    expect(find.text('November 2026'), findsWidgets);
    expect(inside(flow, find.text('Rp900.000')), findsOne);
    await tester.reveal(inside(biggest, find.text('Tagihan')));
    expect(inside(biggest, find.text('100%')), findsOne);
    expect(inside(biggest, find.text('Belanja')), findsNothing);
  });

  testWidgets('menekan grafik memilih periodenya untuk seluruh halaman', (
    tester,
  ) async {
    fill();
    await openReport(tester);
    await tester.touch(inside(flow, find.text('Nov')));
    expect(find.text('November 2026'), findsWidgets);
    await tester.reveal(inside(biggest, find.text('Tagihan')));
    await tester.reveal(find.text('Waktu: November 2026'));
    await tester.touch(inside(flow, find.text('Okt')));
    expect(find.text('Oktober 2026'), findsWidgets);
  });

  testWidgets('menggeser jari di grafik memilih periode yang dilewati', (
    tester,
  ) async {
    fill();
    await openReport(tester);
    Offset above(String month) =>
        tester.getCenter(inside(flow, find.text(month))) - const Offset(0, 60);
    final finger = await tester.startGesture(above('Des'));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveTo(above('Okt'));
    await tester.pumpAndSettle();
    expect(find.text('Oktober 2026'), findsWidgets);
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('Oktober 2026'), findsWidgets);
  });

  testWidgets('uang dari waktu ke waktu berakhir di jumlah sekarang', (
    tester,
  ) async {
    fill();
    await openReport(tester);
    await tester.reveal(inside(worth, find.text('Rp7.499.000')));
    expect(store.totalBalance, 7499000);
    expect(inside(worth, find.text('Sekarang')), findsOne);
    expect(
      inside(worth, find.text('Naik Rp4.399.000 dari bulan sebelumnya')),
      findsOne,
    );
  });

  group('menekan sebuah kategori', () {
    setUp(() {
      fill();
      store
        ..spend(
          25000,
          date: DateTime(2026, 12, 3),
          category: 'shopping',
          note: 'Sandal',
        )
        ..spend(
          70000,
          date: DateTime(2026, 11, 20),
          category: 'shopping',
          note: 'Sepatu',
        );
    });

    Finder inList(Finder what) =>
        find.descendant(of: find.byType(SpendingPage), matching: what);

    testWidgets('menjabarkan transaksinya di waktu yang sedang dilihat', (
      tester,
    ) async {
      await openReport(tester);
      await tester.touch(inside(biggest, find.text('Belanja')));
      expect(inList(find.text('Desember 2026')), findsOne);
      expect(inList(find.text('Rp475.000')), findsOne);
      expect(inList(find.text('-Rp450.000')), findsOne);
      expect(inList(find.text('Sandal')), findsOne);
      expect(inList(find.text('-Rp25.000')), findsOne);
      // Yang terbaru di atas.
      expect(
        tester.getTopLeft(find.text('Sandal')).dy,
        greaterThan(tester.getTopLeft(find.text('-Rp450.000')).dy),
      );
      // Bulan lain dan kategori lain tidak ikut.
      expect(inList(find.text('Sepatu')), findsNothing);
      expect(inList(find.text('-Rp1.000')), findsNothing);

      await tester.goBack();
      await tester.touch(find.byTooltip('Sebelumnya'));
      await tester.touch(inside(biggest, find.text('Tagihan')));
      expect(inList(find.text('November 2026')), findsOne);
      expect(inList(find.text('-Rp900.000')), findsOne);
    });

    testWidgets('grafiknya memilih bulan lain untuk jumlah dan daftarnya', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openReport(tester);
      await tester.touch(inside(biggest, find.text('Belanja')));
      final chart = inList(find.byType(PeriodChart));
      Finder month(String name) =>
          find.descendant(of: chart, matching: find.text(name));
      for (final name in ['Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des']) {
        expect(month(name), findsOne);
      }
      expect(
        tester.getSemantics(month('Des')),
        isSemantics(label: 'Desember 2026, 475000 rupiah', isSelected: true),
      );

      await tester.touch(month('Nov'));
      expect(
        tester.getSemantics(month('Nov')),
        isSemantics(label: 'November 2026, 70000 rupiah', isSelected: true),
      );
      expect(inList(find.text('November 2026')), findsOne);
      expect(inList(find.text('Rp70.000')), findsOne);
      expect(inList(find.text('Sepatu')), findsOne);
      expect(inList(find.text('Sandal')), findsNothing);

      await tester.touch(month('Okt'));
      expect(inList(find.text('Rp0')), findsOne);
      expect(
        inList(find.text('Tidak ada pengeluaran Belanja di waktu ini.')),
        findsOne,
      );
      semantics.dispose();
    });

    testWidgets('puncak grafiknya berjarak dari garis teratas', (tester) async {
      // Jumlah Desember menjadi tepat satu juta.
      store.spend(525000, date: DateTime(2026, 12, 4), category: 'shopping');
      await openReport(tester);
      await tester.touch(inside(biggest, find.text('Belanja')));
      expect(inList(find.text('Rp1.000.000')), findsOne);
      for (final line in ['0', '500\u00a0rb', '1\u00a0jt', '1,5\u00a0jt']) {
        expect(inList(find.text(line)), findsOne, reason: line);
      }
    });

    testWidgets('grafiknya memakai waktu yang dipilih di laporan', (
      tester,
    ) async {
      await openReport(tester);
      await tester.tapText('Minggu');
      await tester.touch(find.byTooltip('Sebelumnya'));
      await tester.touch(find.byTooltip('Sebelumnya'));
      await tester.touch(inside(biggest, find.text('Belanja')));
      expect(inList(find.text('30 Nov – 6 Des')), findsOne);
      expect(inList(find.text('Sandal')), findsOne);
      await tester.touch(inList(find.text('14–20\nDes')));
      expect(inList(find.text('14–20 Desember')), findsOne);
      expect(inList(find.text('Rp450.000')), findsOne);
      expect(inList(find.text('Sandal')), findsNothing);
    });

    testWidgets('setahun dikelompokkan per bulan', (tester) async {
      await openReport(tester);
      await tester.tapText('Tahun');
      await tester.touch(inside(biggest, find.text('Belanja')));
      // Sebagai judul, dan di bawah titiknya.
      expect(inList(find.text('2026')), findsExactly(2));
      expect(inList(find.text('Rp545.000')), findsOne);
      final places = [
        for (final text in [
          'Desember 2026',
          'Sandal',
          'November 2026',
          'Sepatu',
        ])
          tester.getTopLeft(inList(find.text(text))).dy,
      ];
      expect(places, [...places]..sort());
    });

    testWidgets('transaksinya bisa dibuka dan diubah, daftarnya ikut berubah', (
      tester,
    ) async {
      await openReport(tester);
      await tester.touch(inside(biggest, find.text('Belanja')));
      await tester.tapText('Sandal');
      expect(find.byType(TransactionPage), findsOne);
      await tester.fill('Jumlah', '30000');
      await tester.tapText('Simpan');
      expect(inList(find.text('Rp480.000')), findsOne);
      expect(inList(find.text('-Rp30.000')), findsOne);

      for (final t in store.recentTransactions(99)) {
        if (t.categoryId == store.categoryId('shopping')) {
          store.deleteTransaction(t.id!);
        }
      }
      await tester.pumpAndSettle();
      expect(inList(find.text('Belum ada catatan')), findsOne);
      expect(inList(find.text('Rp0')), findsOne);
    });

    testWidgets('tetap lancar walau isinya ribuan', (tester) async {
      for (var i = 0; i < 1500; i++) {
        store.spend(1000, date: DateTime(2026, 1 + i ~/ 130), note: 'Kopi $i');
      }
      await openReport(tester);
      await tester.tapText('Tahun');
      await tester.touch(inside(biggest, find.text('Makanan')));
      // Hanya bulan yang terlihat yang disusun.
      expect(
        find
            .descendant(
              of: find.byType(SpendingPage),
              matching: find.byType(TapRow),
              skipOffstage: false,
            )
            .evaluate()
            .length,
        lessThan(400),
      );
    });

    testWidgets('diucapkan pembaca layar sebagai satu tombol', (tester) async {
      final semantics = tester.ensureSemantics();
      await openReport(tester);
      await tester.reveal(inside(biggest, find.text('Belanja')));
      final row = tester.getSemantics(inside(biggest, find.text('Belanja')));
      expect(row, isSemantics(isButton: true, hasTapAction: true));
      expect(row.label, 'Belanja\n475000 rupiah\n76%');
      semantics.dispose();
    });
  });

  testWidgets('per hari, minggu, dan tahun mulai dari yang sekarang', (
    tester,
  ) async {
    fill();
    await openReport(tester);
    await tester.touch(find.byTooltip('Sebelumnya'));
    for (final (period, name, expense) in [
      ('Hari', 'Hari ini', 'Rp451.000'),
      ('Minggu', '14–20 Desember', 'Rp601.000'),
      ('Tahun', '2026', 'Rp1.501.000'),
    ]) {
      await tester.tapText(period);
      expect(find.text(name), findsWidgets);
      expect(inside(flow, find.text(expense)), findsWidgets, reason: period);
    }
  });

  group('menyimpan laporan', () {
    setUp(fill);

    /// PDF dan font dibaca sungguhan, jadi waktunya juga harus sungguhan.
    Future<void> save(WidgetTester tester, String button) async {
      await tester.reveal(find.text(button));
      await tester.runAsync(() async {
        await tester.tap(find.text(button));
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('untuk waktu yang sedang dilihat', (tester) async {
      await openReport(tester);
      await tester.touch(find.byTooltip('Sebelumnya'));
      await tester.tapText('CSV untuk Excel');
      expect(find.text('Laporan tersimpan'), findsOne);
      final csv = utf8.decode(phone.files['laporan-2026-11.csv']!);
      expect(csv, contains('Gaji November'));
      expect(csv, isNot(contains('450000')));
    });

    testWidgets('sebagai PDF', (tester) async {
      await openReport(tester);
      await tester.tapText('Tahun');
      await save(tester, 'PDF untuk dicetak');
      expect(find.text('Laporan tersimpan'), findsOne);
      final pdf = phone.files['laporan-2026.pdf']!;
      expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
    });

    testWidgets('yang dibatalkan tidak disebut tersimpan', (tester) async {
      phone.savingCancelled = true;
      await openReport(tester);
      await tester.tapText('CSV untuk Excel');
      expect(phone.filesOpened, 1);
      expect(find.text('Laporan tersimpan'), findsNothing);
      phone.savingCancelled = false;
      await tester.tapText('CSV untuk Excel');
      expect(find.text('Laporan tersimpan'), findsOne);
    });

    testWidgets('yang gagal dijelaskan, dan bisa dicoba lagi', (tester) async {
      phone.filesBroken = true;
      await openReport(tester);
      await tester.tapText('CSV untuk Excel');
      expect(
        find.text('Berkas belum tersimpan. Coba pilih tempat lain.'),
        findsOne,
      );
      await tester.waitForNewsToGo();
      phone.filesBroken = false;
      await tester.tapText('CSV untuk Excel');
      expect(find.text('Laporan tersimpan'), findsOne);
    });

    testWidgets('menyebut bahwa laporannya sedang disiapkan', (tester) async {
      phone.filesDelay = const Duration(seconds: 1);
      await openReport(tester);
      await tester.reveal(find.text('CSV untuk Excel'));
      await tester.tap(find.text('CSV untuk Excel'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Sedang menyiapkan laporan…'), findsOne);
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(find.text('Sedang menyiapkan laporan…'), findsNothing);
    });

    testWidgets('menekan dua kali hanya membuka satu jendela', (tester) async {
      phone.filesDelay = const Duration(seconds: 1);
      await openReport(tester);
      await tester.reveal(find.text('CSV untuk Excel'));
      await tester.tap(find.text('CSV untuk Excel'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('CSV untuk Excel'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(phone.filesOpened, 1);
    });
  });
}
