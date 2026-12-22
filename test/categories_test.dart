import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/transactions/category.dart';

import 'helpers.dart';

void main() {
  List<String> names(Store store, {bool income = false}) => [
    for (final c in store.categories(income: income)) store.categoryName(c),
  ];

  test('kategori umum sudah tersedia dalam dua bahasa', () {
    final store = newStore();
    expect(names(store), [
      'Makanan',
      'Transportasi',
      'Belanja',
      'Tagihan',
      'Hiburan',
      'Kesehatan',
      'Pendidikan',
      'Lainnya',
    ]);
    expect(names(store, income: true), [
      'Gaji',
      'Bonus',
      'Hadiah',
      'Usaha',
      'Lainnya',
    ]);
    store.set('language', Language.en.name);
    expect(names(store).take(2), ['Food', 'Transport']);
    expect(names(store, income: true).first, 'Salary');
  });

  test('nama buatan pengguna tidak ikut berganti bahasa', () {
    final store = newStore();
    final food = store.categories().first;
    store
      ..saveCategory(food.copyWith(name: 'Makan siang'))
      ..saveCategory(const Category(name: 'Kucing', icon: 'pet'))
      ..set('language', Language.en.name);
    expect(names(store).first, 'Makan siang');
    expect(names(store).last, 'Kucing');
  });

  test('yang belum dipakai dihapus, yang sudah dipakai tetap di riwayat', () {
    final store = newStore();
    final pet = store.saveCategory(const Category(name: 'Kucing', icon: 'pet'));
    expect(store.deleteCategory(pet), isTrue);
    expect(store.allCategories.containsKey(pet), isFalse);

    final food = store.categoryId('food');
    store
      ..spend(5000)
      ..saveBudget(
        Budget(categoryId: food, period: Period.month, amount: 100000),
      );
    expect(store.deleteCategory(food), isTrue);
    expect(names(store), isNot(contains('Makanan')));
    expect(store.categoryName(store.allCategories[food]!), 'Makanan');
    expect(store.budgets, isEmpty);
  });

  test('kategori terakhir tidak bisa dihapus', () {
    final store = newStore();
    final ids = [for (final c in store.categories()) c.id!];
    for (final id in ids.skip(1)) {
      expect(store.deleteCategory(id), isTrue);
    }
    expect(store.deleteCategory(ids.first), isFalse);
    expect(store.categories(), hasLength(1));
  });
}
