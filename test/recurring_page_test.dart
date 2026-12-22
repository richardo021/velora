import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show FilledButton, OutlinedButton;
import 'package:material_ui/material_ui.dart' show AppBar;
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/recurring/recurring.dart';
import 'package:money_app/transactions/transaction.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  void bill(
    String name, {
    required DateTime start,
    Period every = Period.month,
    int count = 0,
  }) => store.saveRecurring(
    Recurring(
      name: name,
      amount: 350000,
      accountId: store.cash,
      categoryId: store.categoryId('bills'),
      every: every,
      start: start,
      count: count,
    ),
  );

  Future<void> openRecurring(WidgetTester tester) async {
    await tester.openApp();
    await tester.openMenu('Rencana');
    await tester.tapText('Transaksi rutin');
  }

  testWidgets('tagihan bulanan dibuat, lalu HP mengingatkannya', (
    tester,
  ) async {
    await tester.openApp();
    await tester.openMenu('Rencana');
    expect(find.text('Gaji, tagihan, dan langganan'), findsOne);
    await tester.tapText('Transaksi rutin');
    expect(find.text('Belum ada yang rutin'), findsOne);

    await tester.tapText('Tambah');
    await tester.tapText('Simpan');
    expect(find.text('Isi namanya, misalnya Listrik'), findsOne);
    expect(find.text('Isi jumlahnya, misalnya 350.000'), findsOne);
    expect(find.text('Pilih kategorinya'), findsOne);
    await tester.fill('Nama', 'Listrik');
    await tester.fill('Jumlah', '350000');
    await tester.tapText('Tagihan');
    await tester.tapText('Tanggal berikutnya');
    await tester.tap(find.text('25'));
    await tester.pump();
    await tester.tapText('Pilih');
    await tester.tapText('Simpan');

    expect(find.text('Listrik tersimpan'), findsOne);
    expect(find.text('25 Des, lalu tiap bulan'), findsOne);
    expect(find.text('-Rp350.000'), findsOne);
    // Baru diingatkan, belum dicatat.
    expect(store.totalBalance, 0);
    expect(
      [for (final r in phone.reminders) (r.at, r.title)],
      [
        (DateTime(2026, 12, 25, 9), 'Waktunya bayar Listrik'),
        (DateTime(2027, 1, 25, 9), 'Waktunya bayar Listrik'),
        (DateTime(2027, 2, 25, 9), 'Waktunya bayar Listrik'),
      ],
    );
    await tester.goBack();
    expect(find.text('Berikutnya Listrik, 25 Des'), findsOne);
  });

  testWidgets('dicatat dari beranda, lalu berlanjut bulan depan', (
    tester,
  ) async {
    store.setBalance(store.cash, 500000);
    bill('Listrik', start: DateTime(2026, 12, 18));
    await tester.openApp();
    await tester.reveal(find.text('Jangan lupa'));
    expect(find.text('18 Des'), findsOne);
    expect(find.text('Lewati semua'), findsNothing);
    // Berjauhan, dan penuh dari tepi ke tepi seperti tombol di jendela tanya.
    final skip = tester.getRect(find.widgetWithText(OutlinedButton, 'Lewati'));
    final pay = tester.getRect(find.widgetWithText(FilledButton, 'Bayar'));
    expect(pay.left - skip.right, 12);
    expect(skip.width, pay.width);
    expect(skip.left, 411 - pay.right);
    expect(skip.left, lessThanOrEqualTo(40));
    expect(find.text('Catat'), findsNothing);
    await tester.tapText('Bayar');
    expect(find.widgetWithText(AppBar, 'Bayar'), findsOne);
    expect(find.text('350.000'), findsOne);
    await tester.fill('Jumlah', '412000');
    await tester.tapText('Simpan');

    expect(find.text('Jangan lupa'), findsNothing);
    expect(store.recentTransactions(1).single.amount, 412000);
    expect(store.recentTransactions(1).single.note, 'Listrik');
    expect(store.recurring.single.next, DateTime(2027, 1, 18));
    expect(store.recurring.single.amount, 350000);
  });

  testWidgets('uang masuk yang rutin dicatat, bukan dibayar', (tester) async {
    store.saveRecurring(
      Recurring(
        name: 'Gaji',
        amount: 5000000,
        accountId: store.cash,
        categoryId: store.categoryId('salary', income: true),
        income: true,
        every: Period.month,
        start: DateTime(2026, 12, 18),
      ),
    );
    await tester.openApp();
    await tester.reveal(find.text('Jangan lupa'));
    expect(find.text('Bayar'), findsNothing);
    await tester.tapText('Catat');
    expect(find.widgetWithText(AppBar, 'Catat'), findsOne);
    await tester.tapText('Simpan');
    expect(store.totalBalance, 5000000);
  });

  testWidgets('bisa dilewati satu atau semuanya, dan dibatalkan', (
    tester,
  ) async {
    bill('Koran', start: DateTime(2026, 12, 17), every: Period.day);
    await tester.openApp();
    await tester.reveal(find.text('4 kali sejak 17 Des'));
    await tester.tapText('Lewati');
    expect(find.text('Koran dilewati. Berikutnya 18 Des.'), findsOne);
    expect(find.text('3 kali sejak 18 Des'), findsOne);
    await tester.tapText('Batalkan');
    expect(find.text('4 kali sejak 17 Des'), findsOne);

    await tester.tapText('Lewati');
    await tester.tapText('Lewati');
    expect(find.text('2 kali sejak kemarin'), findsOne);
    await tester.tapText('Lewati semua');
    expect(
      find.text('Semua transaksi rutin yang menunggu dilewati.'),
      findsOne,
    );
    expect(find.text('Jangan lupa'), findsNothing);
    expect(store.recentTransactions(5), isEmpty);

    await tester.openMenu('Rencana');
    expect(find.text('Berikutnya Koran, besok'), findsOne);
  });

  testWidgets(
    'Lewati semua di bawah yang rutin, di atas utang yang tidak ikut',
    (tester) async {
      bill('Koran', start: DateTime(2026, 12, 18), every: Period.day);
      bill('Listrik', start: DateTime(2026, 12, 19));
      store.saveDebt(
        Debt(
          person: 'Budi',
          amount: 100000,
          date: today,
          accountId: store.cash,
        ),
      );
      final before = [for (final r in store.recurring) (r.name, r.count)];
      await tester.openApp(size: const Size(411, 1400));
      final skipAll = find.text('Lewati semua');
      expect(skipAll, findsOne);
      for (final name in ['Koran', 'Listrik']) {
        expect(
          tester.getTopLeft(skipAll).dy,
          greaterThan(tester.getBottomLeft(find.text(name)).dy),
        );
      }
      expect(
        tester.getBottomLeft(skipAll).dy,
        lessThan(tester.getTopLeft(find.text('Bayar Budi')).dy),
      );

      await tester.tapText('Lewati semua');
      expect(store.dueRecurring, isEmpty);
      expect(find.text('Bayar Budi'), findsOne);
      expect(skipAll, findsNothing);
      await tester.tapText('Batalkan');
      expect([for (final r in store.recurring) (r.name, r.count)], before);
    },
  );

  testWidgets('yang menunggu dicatat terhitung di Rencana', (tester) async {
    bill('Listrik', start: DateTime(2026, 12, 18));
    bill('Internet', start: today);
    bill('Arisan', start: DateTime(2026, 12, 21));
    await tester.openApp();
    await tester.openMenu('Rencana');
    expect(find.text('2 perlu dicatat'), findsOne);
  });

  testWidgets('mengganti ke pemasukan mengosongkan kategorinya', (
    tester,
  ) async {
    await openRecurring(tester);
    await tester.tapText('Tambah');
    await tester.tapText('Makanan');
    await tester.tapText('Pemasukan');
    await tester.tapText('Simpan');
    expect(find.text('Isi namanya, misalnya Gaji'), findsOne);
    expect(find.text('Pilih kategorinya'), findsOne);
    await tester.fill('Nama', 'Gaji kantor');
    await tester.fill('Jumlah', '5000000');
    await tester.tapText('Gaji');
    await tester.tapText('Tiap minggu');
    await tester.reveal(find.text('Masuk ke'));
    await tester.tapText('Simpan');
    expect(find.text('+Rp5.000.000'), findsOne);
    expect(find.text('Hari ini, lalu tiap minggu'), findsOne);
    expect(store.recurring.single.income, isTrue);
    expect(
      store.recurring.single.categoryId,
      store.categoryId('salary', income: true),
    );
  });

  testWidgets('mengubah jumlahnya tidak menggeser jadwal tanggal 31', (
    tester,
  ) async {
    bill('Sewa', start: DateTime(2026, 10, 31), count: 2);
    await openRecurring(tester);
    await tester.tapText('Sewa');
    expect(find.text('31 Des'), findsOne);
    await tester.fill('Jumlah', '400000');
    await tester.tapText('Simpan');
    final sewa = store.recurring.single;
    expect((sewa.amount, sewa.start), (400000, DateTime(2026, 10, 31)));
    expect(sewa.next, DateTime(2026, 12, 31));
    expect(sewa.occurrence(2), DateTime(2027, 2, 28));
    expect(sewa.occurrence(3), DateTime(2027, 3, 31));
  });

  testWidgets('mengubah tanggalnya memulai jadwal dari tanggal itu', (
    tester,
  ) async {
    bill('Sewa', start: DateTime(2026, 10, 31), count: 2);
    await openRecurring(tester);
    await tester.tapText('Sewa');
    await tester.tapText('Tanggal berikutnya');
    await tester.tap(find.text('28'));
    await tester.pump();
    await tester.tapText('Pilih');
    await tester.tapText('Simpan');
    expect(find.text('28 Des, lalu tiap bulan'), findsOne);
    expect(store.recurring.single.occurrence(1), DateTime(2027, 1, 28));
  });

  testWidgets('dihapus setelah ditanya, dan HP berhenti mengingatkan', (
    tester,
  ) async {
    bill('Listrik', start: DateTime(2026, 12, 25));
    await openRecurring(tester);
    expect(phone.reminders, hasLength(3));
    await tester.tapText('Listrik');
    await tester.tapText('Hapus');
    expect(find.text('Hapus Listrik?'), findsOne);
    await tester.tapText('Batal');
    expect(store.recurring, hasLength(1));
    await tester.tapText('Hapus');
    await tester.tapText('Hapus');
    expect(find.text('Listrik sudah dihapus'), findsOne);
    expect(find.text('Belum ada yang rutin'), findsOne);
    expect(phone.reminders, isEmpty);
  });
}
