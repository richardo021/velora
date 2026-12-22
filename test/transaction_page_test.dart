import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/fields.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/transactions/category.dart';
import 'package:money_app/transactions/record_kinds.dart';
import 'package:money_app/transactions/transaction.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Transaction last() => store.recentTransactions(1).single;

  /// Baris isian [label] di formulir, beserta isinya sekarang.
  Finder row(String label, String value) => find.ancestor(
    of: find.text(value),
    matching: find.ancestor(
      of: find.text(label),
      matching: find.byType(InkWell),
    ),
  );

  testWidgets('pengeluaran tercatat dan mengurangi saldo', (tester) async {
    store.saveAccount(store.account(store.cash), balance: 200000);
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '50000');
    expect(find.text('50.000'), findsOneWidget);
    await tester.tapText('Makanan');
    await tester.fill('Keterangan', 'Makan siang');
    await tester.tapText('Simpan');

    expect(find.text('Pengeluaran Rp50.000 tersimpan'), findsOneWidget);
    expect(store.totalBalance, 150000);
    expect(find.text('Rp150.000'), findsWidgets);
    await tester.reveal(find.text('Makan siang'));
    expect(last().kind, Kind.expense);
    expect(last().amount, 50000);
    expect(last().date, today);
    expect(last().fromId, store.cash);
    expect(last().toId, isNull);
    expect(last().categoryId, store.categoryId('food'));
    expect(last().method, Method.cash);
  });

  testWidgets('uang yang tidak cukup diberitahukan sebelum disimpan', (
    tester,
  ) async {
    store.saveAccount(store.account(store.cash), balance: 30000);
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '50000');
    await tester.tapText('Makanan');
    await tester.tapText('Simpan');
    expect(find.text('Uang tidak cukup'), findsOne);
    expect(find.byIcon(Icons.account_balance_wallet_outlined), findsOne);
    // Angkanya besar dan terpisah, supaya Rp0 pun terlihat jelas.
    expect(find.text('Saldo Uang Tunai'), findsOne);
    expect(find.text('Rp30.000'), findsOne);
    expect(find.text('Mau dipakai'), findsOne);
    expect(find.text('Rp50.000'), findsOne);
    expect(find.text('Kurang'), findsOne);
    expect(find.text('Rp20.000'), findsOne);
    expect(store.recentTransactions(1), isEmpty);

    // Isiannya tetap ada.
    await tester.tapText('Kembali');
    expect(find.text('Uang tidak cukup'), findsNothing);
    expect(find.text('50.000'), findsOne);

    // Uangnya sebenarnya ada, tetapi belum tercatat.
    await tester.tapText('Simpan');
    await tester.tapText('Perbarui saldo');
    await tester.fill('Saldo sekarang', '80000');
    await tester.tapText('Simpan');
    await tester.tapText('Simpan');
    expect(find.text('Pengeluaran Rp50.000 tersimpan'), findsOne);
    expect(store.totalBalance, 30000);
  });

  testWidgets('utang dan piutang bisa dipilih langsung dari halaman catat', (
    tester,
  ) async {
    await tester.openApp();
    await tester.tapText('Uang keluar');
    for (final name in [
      'Pengeluaran',
      'Pemasukan',
      'Transfer',
      'Utang',
      'Piutang',
    ]) {
      expect(find.text(name), findsOne);
    }
    // Baris yang belum dipilih tidak menampilkan tanda pilihan.
    double mark(String name) => tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: find.ancestor(
              of: find.text(name),
              matching: find.byType(Choices<Entry>),
            ),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;
    expect(mark('Pengeluaran'), 1);
    expect(mark('Utang'), 0);
    await tester.fill('Jumlah', '75000');
    await tester.tapText('Utang');
    // Jumlah yang sudah diisi tidak hilang.
    expect(find.text('Pinjam dari siapa'), findsOne);
    expect(find.text('75.000'), findsOne);
    await tester.fill('Pinjam dari siapa', 'Dedi');
    await tester.tapText('Simpan');
    expect(find.text('Utang ke Dedi tersimpan'), findsOne);
    expect(store.debts.single.lent, isFalse);
    expect(store.debts.single.amount, 75000);
    expect(store.totalBalance, 75000);
  });

  testWidgets('dari utang bisa kembali ke pengeluaran tanpa menumpuk halaman', (
    tester,
  ) async {
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.tapText('Piutang');
    expect(find.text('Nama peminjam'), findsOne);
    await tester.tapText('Pengeluaran');
    expect(find.text('Kategori'), findsOne);
    expect(find.text('Nama peminjam'), findsNothing);
    await tester.goBack();
    expect(find.text('Uang keluar'), findsOne);
    expect(find.text('Kategori'), findsNothing);
  });

  testWidgets('yang belum diisi ditunjukkan dan tidak tersimpan', (
    tester,
  ) async {
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.tapText('Simpan');
    expect(find.text('Isi jumlahnya, misalnya 50.000'), findsOneWidget);
    expect(find.text('Pilih kategorinya'), findsOneWidget);
    await tester.fill('Jumlah', '7000');
    await tester.tapText('Simpan');
    expect(find.text('Isi jumlahnya, misalnya 50.000'), findsNothing);
    expect(find.text('Pilih kategorinya'), findsOneWidget);
    expect(store.recentTransactions(1), isEmpty);
  });

  testWidgets('pemasukan masuk ke akun yang dipilih', (tester) async {
    final bank = store.bank;
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.tapText('Pemasukan');
    await tester.fill('Jumlah', '5000000');
    expect(find.text('Makanan'), findsNothing);
    await tester.tapText('Gaji');
    await tester.tapText('Masuk ke');
    await tester.tapText('BCA');
    await tester.tapText('Simpan');
    expect(last().kind, Kind.income);
    expect(last().toId, bank);
    expect(last().fromId, isNull);
    // Bank biasanya menerima uang lewat transfer.
    expect(last().method, Method.transfer);
    expect(store.account(bank).balance, 5000000);
  });

  testWidgets('transfer memindahkan uang tanpa menjadi pengeluaran', (
    tester,
  ) async {
    final bank = store.bank;
    store.saveAccount(store.account(bank), balance: 900000);
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.tapText('Transfer');
    await tester.fill('Jumlah', '250000');
    expect(find.text('Kategori'), findsNothing);
    await tester.tapText('Dari');
    await tester.tapText('BCA');
    await tester.tapText('Simpan');
    expect(find.text('Pilih ke mana uangnya dipindahkan'), findsOneWidget);
    await tester.tapText('Ke');
    await tester.tapText('BCA');
    await tester.tapText('Simpan');
    expect(find.text('Pilih akun yang berbeda dari asalnya'), findsOneWidget);
    expect(store.recentTransactions(1), isEmpty);
    await tester.tapText('Ke');
    await tester.tapText('Uang Tunai');
    await tester.tapText('Simpan');

    expect(store.account(bank).balance, 650000);
    expect(store.account(store.cash).balance, 250000);
    final totals = store.totals(spanOf(Period.month, today));
    expect(totals, (income: 0, expense: 0));
  });

  testWidgets('akun baru bisa dibuat sambil mencatat dan langsung terpilih', (
    tester,
  ) async {
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '12000');
    await tester.tapText('Transportasi');
    await tester.tapText('Dibayar dari');
    await tester.tapText('Tambah akun');
    await tester.tapText('GoPay');
    await tester.fill('Saldo sekarang', '50000');
    await tester.tapText('Simpan');
    expect(row('Dibayar dari', 'GoPay'), findsOneWidget);
    expect(row('Cara bayar', 'Dompet digital'), findsOneWidget);
    await tester.tapText('Simpan');
    expect(store.account(last().fromId!).name, 'GoPay');
    expect(last().method, Method.wallet);
  });

  testWidgets('akun dan cara bayar terakhir dipakai lagi', (tester) async {
    store.saveTransaction(
      Transaction(
        kind: Kind.expense,
        amount: 1000,
        date: today,
        fromId: store.bank,
        categoryId: store.categoryId('food'),
        method: Method.qris,
      ),
    );
    await tester.openApp();
    await tester.tapText('Uang keluar');
    expect(row('Dibayar dari', 'BCA'), findsOneWidget);
    expect(row('Cara bayar', 'QRIS'), findsOneWidget);
  });

  testWidgets('tanggalnya bisa dimundurkan, tidak bisa ke masa depan', (
    tester,
  ) async {
    store.setBalance(store.cash, 100000);
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '9000');
    await tester.tapText('Makanan');
    await tester.tapText('Tanggal');
    await tester.tap(find.text('21'));
    await tester.pump();
    await tester.tapText('Pilih');
    expect(row('Tanggal', 'Hari ini'), findsOneWidget);
    await tester.tapText('Tanggal');
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.tapText('Pilih');
    expect(row('Tanggal', '3 Des'), findsOneWidget);
    await tester.tapText('Simpan');
    expect(last().date, DateTime(2026, 12, 3));
  });

  testWidgets('catatan bisa diubah', (tester) async {
    store.spend(50000, note: 'Makan siang');
    await tester.openApp();
    await tester.tapText('Makan siang');
    expect(find.text('Ubah catatan'), findsOneWidget);
    // Catatan yang sudah ada tidak bisa diubah menjadi utang.
    expect(find.text('Utang'), findsNothing);
    await tester.fill('Jumlah', '45000');
    await tester.tapText('Hiburan');
    await tester.tapText('Simpan');
    expect(last().amount, 45000);
    expect(last().categoryId, store.categoryId('fun'));
    expect(last().note, 'Makan siang');
    expect(store.recentTransactions(9), hasLength(1));
  });

  testWidgets('catatan terhapus hanya setelah ditanya', (tester) async {
    store.spend(50000, note: 'Makan siang');
    await tester.openApp();
    await tester.tapText('Makan siang');
    await tester.tapText('Hapus catatan');
    expect(find.textContaining('Makan siang Rp50.000'), findsOneWidget);
    await tester.tapText('Batal');
    expect(store.recentTransactions(1), hasLength(1));
    await tester.tapText('Hapus catatan');
    await tester.tapText('Hapus');
    expect(store.recentTransactions(1), isEmpty);
    expect(find.text('Catatan sudah dihapus'), findsOneWidget);
    expect(find.text('Belum ada catatan'), findsOneWidget);
  });

  testWidgets('kategori yang sudah dihapus tetap tampil di catatannya', (
    tester,
  ) async {
    store.spend(50000, category: 'fun', note: 'Nonton');
    store.deleteCategory(store.categoryId('fun'));
    await tester.openApp();
    await tester.tapText('Nonton');
    expect(find.text('Hiburan'), findsOneWidget);
    await tester.goBack();
    await tester.tapText('Uang keluar');
    expect(find.text('Hiburan'), findsNothing);
  });

  testWidgets('keluar sebelum menyimpan ditanya dulu', (tester) async {
    await tester.openApp();
    await tester.tapText('Uang keluar');
    // Tanpa isian, tidak ada yang perlu ditanyakan.
    await tester.goBack();
    expect(find.text('Simpan'), findsNothing);

    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '50000');
    await tester.goBack();
    expect(find.text('Keluar tanpa menyimpan?'), findsOneWidget);
    await tester.tapText('Lanjut mengisi');
    expect(find.text('50.000'), findsOneWidget);
    await tester.goBack();
    await tester.tapText('Keluar');
    expect(find.text('Simpan'), findsNothing);
    expect(store.recentTransactions(1), isEmpty);
  });

  testWidgets('gagal menyimpan dijelaskan dan isiannya tetap ada', (
    tester,
  ) async {
    store.setBalance(store.cash, 100000);
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '50000');
    await tester.tapText('Makanan');
    store.db.execute('PRAGMA query_only = ON');
    await tester.tapText('Simpan');
    expect(find.textContaining('Belum tersimpan'), findsOneWidget);
    expect(find.text('50.000').hitTestable(), findsOneWidget);
    store.db.execute('PRAGMA query_only = OFF');
    await tester.tapText('Simpan');
    expect(last().amount, 50000);
  });

  testWidgets('pengguna diberi tahu saat anggaran hampir habis dan terlewati', (
    tester,
  ) async {
    store.setBalance(store.cash, 200000);
    store.saveBudget(
      Budget(
        categoryId: store.categoryId('food'),
        period: Period.month,
        amount: 100000,
      ),
    );
    await tester.openApp();
    Future<void> spend(String amount) async {
      await tester.tapText('Uang keluar');
      await tester.fill('Jumlah', amount);
      await tester.tapText('Makanan');
      await tester.tapText('Simpan');
    }

    await spend('70000');
    expect(phone.notifications, isEmpty);
    await spend('15000');
    expect(phone.notifications.single, (
      'Anggaran Makanan bulan ini hampir habis',
      'Tinggal Rp15.000 dari Rp100.000.',
    ));
    expect(find.textContaining('bulan ini hampir habis'), findsOneWidget);
    // Yang sudah diberitahukan tidak diulang.
    await spend('1000');
    expect(phone.notifications, hasLength(1));
    await spend('20000');
    expect(phone.notifications.last, (
      'Anggaran Makanan bulan ini terlewati',
      'Sudah lebih Rp6.000 dari batas Rp100.000.',
    ));
  });

  testWidgets('papan ketik tidak muncul lagi setelah memilih', (tester) async {
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '50000');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tapText('Cara bayar');
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tapText('QRIS');
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.fill('Jumlah', '60000');
    await tester.tapText('Makanan');
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tapText('Tanggal');
    await tester.tapText('Batal');
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('akun tabungan hanya muncul untuk transfer', (tester) async {
    store.saveAccount(
      const Account(name: 'Laptop', kind: AccountKind.saving, target: 9000000),
    );
    await tester.openApp();
    await tester.tapText('Uang keluar');
    await tester.tapText('Dibayar dari');
    expect(find.text('Laptop'), findsNothing);
    await tester.goBack();
    await tester.tapText('Transfer');
    await tester.tapText('Ke');
    expect(find.text('Laptop'), findsOneWidget);
  });

  testWidgets('keterangan yang panjang turun ke bawah, bukan ke samping', (
    tester,
  ) async {
    await tester.openApp();
    await tester.tapText('Uang keluar');
    final note = find.widgetWithText(TextField, 'Keterangan');
    await tester.fill('Keterangan', 'Makan');
    final before = tester.getSize(note).height;
    await tester.fill('Keterangan', 'Makan siang bersama teman ' * 4);
    expect(tester.getSize(note).height, greaterThan(before * 1.5));
    final typed = tester.renderObject<RenderEditable>(
      find.descendant(
        of: note,
        matching: find.byElementPredicate(
          (e) => e.renderObject is RenderEditable,
        ),
      ),
    );
    expect(typed.maxScrollExtent, 0);
    await tester.fill('Keterangan', 'dua\nbaris');
    expect(find.text('dua\nbaris'), findsNothing);
    expect(find.text('dua baris'), findsOne);
  });
}
