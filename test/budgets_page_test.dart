import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Future<void> openBudgets(WidgetTester tester) async {
    await tester.openApp();
    await tester.openMenu('Rencana');
    await tester.tapText('Anggaran');
  }

  void monthly(int amount) =>
      store.saveBudget(Budget(period: Period.month, amount: amount));

  testWidgets('anggaran satu kategori dibuat dan langsung menghitung', (
    tester,
  ) async {
    store
      ..spend(50000)
      ..spend(70000, category: 'transport')
      ..spend(9000, date: DateTime(2026, 12, 13));
    await tester.openApp();
    await tester.openMenu('Rencana');
    expect(find.text('Atur batas pengeluaran'), findsOne);
    await tester.tapText('Anggaran');
    expect(find.text('Belum ada anggaran'), findsOne);

    await tester.tapText('Tambah anggaran');
    await tester.tapText('Simpan');
    expect(find.text('Isi batasnya, misalnya 1.000.000'), findsOne);
    await tester.tapText('Makanan');
    await tester.tapText('Seminggu');
    await tester.fill('Batas pengeluaran', '200000');
    await tester.tapText('Simpan');
    expect(find.text('Anggaran Makanan minggu ini tersimpan'), findsOne);
    expect(find.text('Anggaran Makanan minggu ini'), findsOne);
    expect(find.text('Sisa Rp150.000'), findsOne);
    expect(find.text('Terpakai Rp50.000 dari Rp200.000'), findsOne);
    // Minggu ini tinggal hari ini, jadi sama saja dengan sisanya.
    expect(find.textContaining('per hari'), findsNothing);

    await tester.goBack();
    expect(find.text('Sisa Rp150.000'), findsOne);
  });

  testWidgets('keadaan anggaran disebut dengan kata, bukan hanya warna', (
    tester,
  ) async {
    monthly(1000000);
    store.spend(400000);
    await openBudgets(tester);
    expect(find.text('Sisa Rp600.000'), findsOne);
    // Dua belas hari lagi sampai akhir bulan.
    expect(find.text('Aman dipakai Rp50.000 per hari'), findsOne);
    expect(find.text('Hampir habis'), findsNothing);

    store.spend(450000);
    await tester.pumpAndSettle();
    expect(find.text('Hampir habis'), findsOne);
    expect(find.text('Sisa Rp150.000'), findsOne);

    store.spend(200000);
    await tester.pumpAndSettle();
    expect(find.text('Melewati batas'), findsOne);
    expect(find.text('Lebih Rp50.000'), findsOne);
    expect(find.textContaining('Aman dipakai'), findsNothing);
    await tester.goBack();
    expect(find.text('Lebih Rp50.000'), findsOne);
  });

  testWidgets('batasnya bisa diubah, dan terhapus hanya setelah ditanya', (
    tester,
  ) async {
    monthly(1000000);
    store
      ..earn(500000)
      ..spend(400000);
    await openBudgets(tester);
    await tester.tapText('Anggaran bulan ini');
    await tester.fill('Batas pengeluaran', '2000000');
    await tester.tapText('Seminggu');
    await tester.tapText('Simpan');
    expect(store.budgets.single.amount, 2000000);

    await tester.tapText('Anggaran minggu ini');
    await tester.tapText('Hapus anggaran');
    expect(find.text('Hapus anggaran ini?'), findsOne);
    await tester.tapText('Batal');
    expect(store.budgets, hasLength(1));
    await tester.tapText('Hapus anggaran');
    await tester.tapText('Hapus');
    expect(find.text('Anggaran sudah dihapus'), findsOne);
    expect(find.text('Belum ada anggaran'), findsOne);
    expect(store.totalBalance, 100000);
  });

  group('izin pemberitahuan', () {
    setUp(() {
      monthly(1000000);
      phone.allowsNotifications = false;
    });

    testWidgets('diminta dari sini, lalu ajakannya hilang', (tester) async {
      await openBudgets(tester);
      expect(find.text('Pengingat belum aktif'), findsOne);
      await tester.tapText('Aktifkan pengingat');
      expect(phone.allowsNotifications, isTrue);
      expect(phone.openedNotificationSettings, isFalse);
      expect(find.text('Pengingat belum aktif'), findsNothing);
    });

    testWidgets('yang pernah ditolak diberikan lewat setelan HP', (
      tester,
    ) async {
      phone.grantsNotifications = false;
      await openBudgets(tester);
      await tester.tapText('Aktifkan pengingat');
      expect(phone.openedNotificationSettings, isTrue);
      expect(find.text('Pengingat belum aktif'), findsOne);
      phone.allowsNotifications = true;
      await tester.leaveFor(const Duration(seconds: 10));
      expect(find.text('Pengingat belum aktif'), findsNothing);
    });
  });
}
