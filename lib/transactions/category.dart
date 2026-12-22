import 'package:sqlite3/sqlite3.dart';

import '../core/store.dart';
import '../core/words.dart';

class Category {
  const Category({
    this.id,
    this.income = false,
    required this.name,
    required this.icon,
  });

  Category._(Row row)
    : id = row['id'] as int,
      income = row['income'] == 1,
      name = row['name'] as String,
      icon = row['icon'] as String;

  final int? id;
  final bool income;

  /// Kosong untuk kategori bawaan yang belum dinamai ulang.
  final String name;

  /// Salah satu kunci di categoryIcons.
  final String icon;

  Category copyWith({String? name, String? icon}) => Category(
    id: id,
    income: income,
    name: name ?? this.name,
    icon: icon ?? this.icon,
  );
}

extension Categories on Store {
  List<Category> categories({bool income = false}) => [
    for (final row in db.select(
      'SELECT * FROM categories WHERE income = ? AND hidden = 0 ORDER BY id',
      [income ? 1 : 0],
    ))
      Category._(row),
  ];

  /// Termasuk yang sudah dihapus, karena riwayat masih menyebutnya.
  Map<int, Category> get allCategories => {
    for (final row in db.select('SELECT * FROM categories'))
      row['id'] as int: Category._(row),
  };

  String categoryName(Category category) {
    if (category.name.isNotEmpty) return category.name;
    return switch (category.icon) {
      'food' => t('Makanan', 'Food'),
      'transport' => t('Transportasi', 'Transport'),
      'shopping' => t('Belanja', 'Shopping'),
      'bills' => t('Tagihan', 'Bills'),
      'fun' => t('Hiburan', 'Fun'),
      'health' => t('Kesehatan', 'Health'),
      'school' => t('Pendidikan', 'Education'),
      'salary' => t('Gaji', 'Salary'),
      'bonus' => 'Bonus',
      'gift' => t('Hadiah', 'Gift'),
      'business' => t('Usaha', 'Business'),
      _ => t('Lainnya', 'Other'),
    };
  }

  int saveCategory(Category category) => write(() {
    final id = category.id;
    if (id == null) {
      db.execute(
        'INSERT INTO categories(income, name, icon) VALUES (?, ?, ?)',
        [category.income ? 1 : 0, category.name, category.icon],
      );
      return db.lastInsertRowId;
    }
    db.execute('UPDATE categories SET name = ?, icon = ? WHERE id = ?', [
      category.name,
      category.icon,
      id,
    ]);
    return id;
  });

  /// False bila itu kategori terakhir, karena setiap transaksi membutuhkannya.
  bool deleteCategory(int id) {
    if (categories(income: allCategories[id]!.income).length == 1) return false;
    write(() {
      db.execute('DELETE FROM budgets WHERE category_id = ?', [id]);
      final used = db.select(
        'SELECT 1 FROM transactions WHERE category_id = ?1 '
        'UNION SELECT 1 FROM recurring WHERE category_id = ?1',
        [id],
      ).isNotEmpty;
      db.execute(
        used
            ? 'UPDATE categories SET hidden = 1 WHERE id = ?'
            : 'DELETE FROM categories WHERE id = ?',
        [id],
      );
    });
    return true;
  }
}
