import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/transactions/transaction.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Future<void> openDebts(WidgetTester tester) async {
    await tester.openApp();
    await tester.openMenu('Rencana');
    await tester.tapText('Utang dan piutang');
  }

  /// Utang ke Budi yang uangnya masuk ke uang tunai, sebagian sudah [paid].
  int budi({int paid = 0, DateTime? due}) {
    final id = store.saveDebt(
      Debt(
        person: 'Budi',
        amount: 500000,
        date: DateTime(2026, 12, 5),
        due: due,
        accountId: store.cash,
      ),
    );
    if (paid > 0) {
      store.payDebt(
        id,
        amount: paid,
        date: DateTime(2026, 12, 10),
        accountId: store.cash,
      );
    }
    return id;
  }

  testWidgets('piutang yang tidak kembali, dari halamannya', (tester) async {
    store.earn(1000000);
    store.saveDebt(
      Debt(
        lent: true,
        person: 'Siti',
        amount: 250000,
        date: DateTime(2026, 12, 5),
        accountId: store.cash,
      ),
    );
    await openDebts(tester);
    await tester.tapText('Siti');
    await tester.tapText('Anggap tidak kembali');
    expect(
      find.text(
        'Sisa Rp250.000 dicatat sebagai pengeluaran hari ini. Saldo akun '
        'tidak berubah.',
      ),
      findsOne,
    );
    await tester.tapText('Ya');
    expect(find.text('Tidak kembali'), findsWidgets);
    expect(find.text('Sudah dibayar Rp0 dari Rp250.000'), findsOne);
    expect(find.text('Anggap tidak kembali'), findsNothing);
    expect(store.totalBalance, 750000);
    expect(store.totals(spanOf(Period.month, today)).expense, 250000);
    await tester.goBack();
    expect(find.text('Sudah selesai'), findsOne);
    await tester.goBack();
    await tester.openMenu('Beranda');
    await tester.reveal(find.text('Piutang tidak kembali, Siti'));
    // Uang yang dipinjamkan, lalu sisanya yang tidak kembali.
    expect(find.text('-Rp250.000'), findsExactly(2));
  });

  testWidgets('utang bisa tidak ditampilkan di beranda', (tester) async {
    budi();
    await tester.openApp();
    expect(find.text('Bayar Budi'), findsOne);
    await tester.tapText('Bayar Budi');
    await tester.tapText('Tampilkan di Beranda');
    await tester.goBack();
    expect(find.text('Bayar Budi'), findsNothing);
    expect(find.text('Jangan lupa'), findsNothing);
  });

  testWidgets('uang yang dipinjam masuk ke saldo, beserta batas bayarnya', (
    tester,
  ) async {
    await tester.openApp();
    await tester.openMenu('Rencana');
    expect(find.text('Uang yang dipinjam dan dipinjamkan'), findsOne);
    await tester.tapText('Utang dan piutang');
    expect(find.text('Tidak ada utang'), findsOne);

    await tester.tapText('Tambah');
    await tester.tapText('Simpan');
    expect(find.text('Isi namanya, misalnya Budi'), findsOne);
    expect(find.text('Isi jumlahnya, misalnya 500.000'), findsOne);
    await tester.fill('Pinjam dari siapa', 'Budi');
    await tester.fill('Jumlah', '500000');
    await tester.tapText('Jatuh tempo');
    await tester.tap(find.text('22'));
    await tester.pump();
    await tester.tapText('Pilih');
    await tester.tapText('Simpan');

    expect(find.text('Utang ke Budi tersimpan'), findsOne);
    expect(find.text('Tidak ada utang'), findsNothing);
    expect(find.text('Utang saya'), findsOne);
    expect(find.text('Rp500.000 masih harus Anda bayar'), findsOne);
    expect(find.text('Jatuh tempo 22 Des'), findsOne);
    expect(store.totalBalance, 500000);
    await tester.goBack();
    expect(find.text('Utang Rp500.000'), findsOne);
  });

  testWidgets('boleh dibayar sebagian, sampai lunas', (tester) async {
    budi();
    await openDebts(tester);
    await tester.tapText('Budi');
    expect(find.text('Anda meminjam dari Budi'), findsOne);
    expect(find.text('Sisa Rp500.000'), findsOne);

    await tester.tapText('Bayar utang');
    expect(find.text('Sisa Rp500.000. Boleh dibayar sebagian.'), findsOne);
    await tester.fill('Jumlah dibayar', '600000');
    await tester.tapText('Simpan');
    expect(find.text('Sisanya hanya Rp500.000'), findsOne);
    await tester.fill('Jumlah dibayar', '200000');
    await tester.tapText('Simpan');
    expect(find.text('Pembayaran tersimpan, sisa Rp300.000'), findsOne);
    expect(find.text('Sudah dibayar Rp200.000 dari Rp500.000'), findsOne);
    expect(store.totalBalance, 300000);

    // Sisanya sudah terisi, jadi melunasi cukup dua kali tekan.
    await tester.tapText('Bayar utang');
    await tester.tapText('Simpan');
    expect(find.text('Lunas! Pembayaran tersimpan'), findsOne);
    expect(find.text('Bayar utang'), findsNothing);
    expect(store.totalBalance, 0);
    await tester.goBack();
    expect(find.text('Sudah selesai'), findsOne);
    expect(find.text('Utang saya'), findsNothing);
  });

  testWidgets('tambah dari halaman utang hanya menawarkan utang dan piutang', (
    tester,
  ) async {
    await openDebts(tester);
    await tester.tapText('Tambah');
    expect(find.text('Utang piutang'), findsOne);
    expect(find.text('Utang'), findsOne);
    expect(find.text('Piutang'), findsOne);
    for (final other in ['Pengeluaran', 'Pemasukan', 'Transfer']) {
      expect(find.text(other), findsNothing);
    }
  });

  testWidgets('piutang memakai kata-kata dari sisi yang meminjamkan', (
    tester,
  ) async {
    store.earn(250000);
    await openDebts(tester);
    await tester.tapText('Tambah');
    await tester.tapText('Piutang');
    await tester.reveal(find.text('Uangnya dari'));
    await tester.fill('Nama peminjam', 'Ani');
    await tester.fill('Jumlah', '200000');
    await tester.tapText('Simpan');
    expect(find.text('Piutang Ani tersimpan'), findsOne);
    expect(find.text('Piutang saya'), findsOne);
    expect(find.text('Rp200.000 akan dibayar kepada Anda'), findsOne);
    expect(store.totalBalance, 50000);

    await tester.tapText('Ani');
    expect(find.text('Ani meminjam dari Anda'), findsOne);
    await tester.tapText('Catat pembayaran');
    await tester.reveal(find.text('Masuk ke'));
    await tester.tapText('Simpan');
    expect(store.totalBalance, 250000);
  });

  testWidgets('meminjamkan lebih dari uang yang ada diberitahukan lebih dulu', (
    tester,
  ) async {
    store.earn(250000);
    await openDebts(tester);
    await tester.tapText('Tambah');
    await tester.tapText('Piutang');
    await tester.fill('Nama peminjam', 'Ani');
    await tester.fill('Jumlah', '300000');
    await tester.tapText('Simpan');
    expect(find.text('Uang tidak cukup'), findsOne);
    expect(store.debts, isEmpty);
    await tester.tapText('Kembali');
    await tester.fill('Jumlah', '250000');
    await tester.tapText('Simpan');
    expect(find.text('Piutang Ani tersimpan'), findsOne);
    expect(store.totalBalance, 0);

    // Uang pinjaman itu sendiri tidak menghalangi perubahannya.
    await tester.tapText('Ani');
    await tester.tapText('Ubah');
    await tester.fill('Keterangan', 'Untuk sekolah');
    await tester.tapText('Simpan');
    expect(store.debts.single.note, 'Untuk sekolah');
    expect(store.totalBalance, 0);
  });

  testWidgets('membayar utang lebih dari uang yang ada diberitahukan lebih '
      'dulu', (tester) async {
    budi();
    store.spend(400000);
    await openDebts(tester);
    await tester.tapText('Budi');
    await tester.tapText('Bayar utang');
    await tester.tapText('Simpan');
    expect(find.text('Uang tidak cukup'), findsOne);
    expect(store.totalBalance, 100000);
    await tester.tapText('Kembali');
    await tester.fill('Jumlah dibayar', '100000');
    await tester.tapText('Simpan');
    expect(find.text('Pembayaran tersimpan, sisa Rp400.000'), findsOne);
    expect(store.totalBalance, 0);
  });

  testWidgets('utang lama bisa dicatat tanpa mengubah saldo', (tester) async {
    await openDebts(tester);
    await tester.tapText('Tambah');
    await tester.fill('Pinjam dari siapa', 'Budi');
    await tester.fill('Jumlah', '500000');
    await tester.tapText('Uangnya masuk ke');
    await tester.tapText('Jangan ubah saldo');
    await tester.tapText('Simpan');
    expect(store.debtLeft, (owe: 500000, owed: 0));
    expect(store.totalBalance, 0);
  });

  testWidgets('diubah tanpa melupakan yang sudah dibayar', (tester) async {
    budi(paid: 200000, due: DateTime(2026, 12, 18));
    await openDebts(tester);
    expect(find.text('Lewat 2 hari'), findsOne);
    await tester.tapText('Budi');
    await tester.tapText('Ubah');
    await tester.fill('Jumlah', '100000');
    await tester.tapText('Simpan');
    expect(
      find.text('Sudah dibayar Rp200.000, jadi tidak bisa kurang dari itu'),
      findsOne,
    );
    await tester.fill('Jumlah', '400000');
    await tester.tapText('Hapus jatuh tempo');
    await tester.tapText('Simpan');
    expect(find.text('Sisa Rp200.000'), findsOne);
    await tester.goBack();
    expect(find.text('Tanpa batas waktu'), findsOne);
    expect(store.totalBalance, 200000);
  });

  testWidgets('pembayaran yang salah catat bisa dihapus', (tester) async {
    budi(paid: 200000);
    store.payDebt(
      store.debts.single.id!,
      amount: 50000,
      date: today,
      accountId: store.cash,
    );
    await openDebts(tester);
    await tester.tapText('Budi');
    await tester.reveal(find.byTooltip('Hapus pembayaran hari ini'));
    await tester.touch(find.byTooltip('Hapus pembayaran 10 Des'));
    expect(find.text('Hapus pembayaran ini?'), findsOne);
    await tester.tapText('Batal');
    expect(store.debts.single.paid, 250000);

    await tester.touch(find.byTooltip('Hapus pembayaran 10 Des'));
    await tester.tapText('Hapus');
    expect(find.text('Pembayaran dihapus'), findsOne);
    expect(store.debts.single.paid, 50000);
    expect(find.text('Sisa Rp450.000'), findsOne);
  });

  testWidgets('menghapus catatannya mengembalikan saldo', (tester) async {
    budi(paid: 200000);
    await openDebts(tester);
    await tester.tapText('Budi');
    await tester.tapText('Hapus catatan');
    expect(find.text('Hapus catatan ini?'), findsOne);
    await tester.tapText('Hapus');
    expect(find.text('Catatan sudah dihapus'), findsOne);
    expect(find.text('Tidak ada utang'), findsOne);
    expect(store.totalBalance, 0);
  });

  testWidgets('semua yang belum lunas diingatkan di beranda, juga yang tanpa '
      'batas waktu', (tester) async {
    budi(due: DateTime(2026, 12, 27));
    store
      ..saveDebt(
        Debt(
          lent: true,
          person: 'Ani',
          amount: 200000,
          date: today,
          due: DateTime(2026, 12, 21),
        ),
      )
      ..saveDebt(
        Debt(
          person: 'Citra',
          amount: 100000,
          date: today,
          due: DateTime(2027, 6, 1),
        ),
      )
      ..saveDebt(Debt(person: 'Eka', amount: 50000, date: today))
      ..saveDebt(Debt(lent: true, person: 'Fajar', amount: 70000, date: today));
    final paid = store.saveDebt(
      Debt(person: 'Dedi', amount: 100000, date: today, due: today),
    );
    store.payDebt(paid, amount: 100000, date: today, accountId: store.cash);
    await tester.openApp();
    await tester.reveal(find.text('Bayar Budi'));
    expect(find.text('Jatuh tempo 27 Des'), findsOne);
    expect(find.text('Tagih Ani'), findsOne);
    expect(find.text('Jatuh tempo besok'), findsOne);
    expect(find.text('Bayar Dedi'), findsNothing);
    // Yang paling dekat di atas, yang tanpa batas waktu di bawah.
    await tester.reveal(find.text('Tagih Fajar'));
    final places = [
      for (final title in [
        'Tagih Ani',
        'Bayar Budi',
        'Bayar Citra',
        'Bayar Eka',
        'Tagih Fajar',
      ])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(places, [...places]..sort());
    expect(find.text('Tanpa batas waktu'), findsExactly(2));
    await tester.tapText('Tagih Ani');
    expect(find.text('Ani meminjam dari Anda'), findsOne);
  });
}
