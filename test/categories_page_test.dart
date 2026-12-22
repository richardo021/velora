import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/transactions/category.dart';
import 'package:money_app/transactions/transaction.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Category named(String name, {bool income = false}) => store
      .categories(income: income)
      .singleWhere((c) => store.categoryName(c) == name);

  Future<void> openCategories(WidgetTester tester) async {
    await tester.openApp();
    await tester.openMenu('Setelan');
    await tester.tapText('Kategori');
  }

  Future<void> pickPicture(WidgetTester tester, String name) =>
      tester.touch(find.byTooltip(name));

  testWidgets('kategori baru bisa langsung dipakai mencatat', (tester) async {
    store.setBalance(store.cash, 100000);
    await openCategories(tester);
    await tester.tapText('Tambah kategori');
    await tester.tapText('Simpan');
    expect(find.text('Isi namanya, misalnya Bensin'), findsOne);
    await tester.fill('Nama kategori', 'Kucing');
    await pickPicture(tester, 'Hewan');
    await tester.tapText('Simpan');
    expect(find.text('Kategori Kucing tersimpan'), findsOne);
    expect(named('Kucing').icon, 'pet');

    await tester.goBack();
    await tester.openMenu('Beranda');
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '80000');
    await tester.tapText('Kucing');
    await tester.tapText('Simpan');
    final saved = store.recentTransactions(1).single;
    expect(saved.categoryId, named('Kucing').id);
  });

  testWidgets('kategori pemasukan terpisah dari pengeluaran', (tester) async {
    await openCategories(tester);
    expect(find.text('Gaji'), findsNothing);
    await tester.tapText('Pemasukan');
    expect(find.text('Gaji'), findsOne);
    await tester.tapText('Tambah kategori');
    await tester.fill('Nama kategori', 'Jualan kue');
    await tester.tapText('Simpan');
    expect(named('Jualan kue', income: true).income, isTrue);
    expect(store.categories(), hasLength(8));
  });

  testWidgets('nama bawaan mengikuti bahasa selama tidak diganti', (
    tester,
  ) async {
    await openCategories(tester);
    // Disimpan tanpa perubahan.
    await tester.tapText('Makanan');
    await tester.tapText('Simpan');
    // Hanya gambarnya yang diganti.
    await tester.tapText('Hiburan');
    await pickPicture(tester, 'Olahraga');
    await tester.tapText('Simpan');
    expect(named('Hiburan').icon, 'sport');
    // Hanya namanya yang diganti.
    await tester.tapText('Belanja');
    await tester.fill('Nama kategori', 'Belanja pasar');
    await tester.tapText('Simpan');

    store.set('language', Language.en.name);
    final names = [for (final c in store.categories()) store.categoryName(c)];
    expect(names, containsAll(['Food', 'Hiburan', 'Belanja pasar']));
  });

  testWidgets('yang dihapus tetap tampil di catatan lama', (tester) async {
    store
      ..spend(50000, category: 'fun')
      ..saveBudget(
        Budget(
          period: Period.month,
          amount: 100000,
          categoryId: store.categoryId('fun'),
        ),
      );
    await openCategories(tester);
    await tester.tapText('Hiburan');
    await tester.tapText('Hapus kategori');
    expect(find.text('Hapus kategori Hiburan?'), findsOne);
    await tester.tapText('Batal');
    expect(store.categories(), hasLength(8));

    await tester.tapText('Hapus kategori');
    await tester.tapText('Hapus');
    expect(find.text('Kategori Hiburan sudah dihapus'), findsOne);
    expect(find.text('Hiburan'), findsNothing);
    expect(store.budgets, isEmpty);
    await tester.goBack();
    await tester.openMenu('Riwayat');
    // Di lingkaran pengeluaran dan di catatannya.
    expect(find.text('Hiburan'), findsExactly(2));
  });

  testWidgets('kategori terakhir tidak bisa dihapus', (tester) async {
    for (final category in store.categories().skip(1)) {
      store.deleteCategory(category.id!);
    }
    await openCategories(tester);
    await tester.tapText('Makanan');
    await tester.tapText('Hapus kategori');
    await tester.tapText('Hapus');
    expect(
      find.text('Ini satu-satunya kategori, jadi tidak bisa dihapus.'),
      findsOne,
    );
    expect(find.text('Ubah kategori'), findsOne);
    expect(store.categories(), hasLength(1));
  });
}
