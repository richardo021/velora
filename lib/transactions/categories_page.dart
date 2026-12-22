import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/widgets.dart';
import 'category.dart';

/// Mengatur kategori pengeluaran dan pemasukan.
class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  bool _income = false;

  void _open([Category? category]) =>
      push<void>(context, CategoryPage(category: category, income: _income));

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return SubPage(
      title: context.t('Kategori', 'Categories'),
      bottom: FilledButton.icon(
        onPressed: _open,
        icon: const Icon(Icons.add),
        label: Text(context.t('Tambah kategori', 'Add category')),
      ),
      children: [
        Choices(
          values: const [false, true],
          value: _income,
          name: (income) => income
              ? context.t('Pemasukan', 'Income')
              : context.t('Pengeluaran', 'Expenses'),
          onPick: (income) => setState(() => _income = income),
        ),
        const SizedBox(height: 20),
        CardList(
          children: [
            for (final category in store.categories(income: _income))
              MenuRow(
                icon: categoryIcon(category.icon),
                title: store.categoryName(category),
                onTap: () => _open(category),
              ),
          ],
        ),
      ],
    );
  }
}

/// Membuat atau mengubah kategori.
class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key, this.category, required this.income});

  final Category? category;
  final bool income;

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  late final _old = widget.category;
  late final _name = TextEditingController(
    text: _old == null ? '' : context.store.categoryName(_old),
  );
  late var _icon = _old?.icon ?? 'other';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String _save() {
    final store = context.store;
    final name = _name.text.trim();
    store.saveCategory(
      Category(
        id: _old?.id,
        income: widget.income,
        // Nama bawaan tetap mengikuti bahasa aplikasi selama gambarnya sama,
        // karena gambar itulah yang menentukan namanya.
        name:
            _old != null &&
                name == store.categoryName(_old) &&
                _icon == _old.icon
            ? _old.name
            : name,
        icon: _icon,
      ),
    );
    return context.t('Kategori $name tersimpan', 'Category $name saved');
  }

  void _delete() {
    final store = context.store;
    final name = store.categoryName(_old!);
    askToDelete(
      context,
      title: context.t('Hapus kategori $name?', 'Delete category $name?'),
      body: context.t(
        'Catatan lama tetap memakai nama ini. Anggaran untuk kategori ini '
            'ikut dihapus.',
        'Past records keep this name. The budget for this category is deleted '
            'too.',
      ),
      news: context.t('Kategori $name sudah dihapus', 'Category $name deleted'),
      delete: () => store.deleteCategory(_old.id!)
          ? null
          : context.t(
              'Ini satu-satunya kategori, jadi tidak bisa dihapus.',
              'This is the only category, so it cannot be deleted.',
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final picked = IconButton.styleFrom(
      foregroundColor: colors.primary,
      backgroundColor: colors.secondaryContainer,
      side: BorderSide(color: colors.primary, width: 2.5),
    );
    return FormPage(
      title: _old == null
          ? context.t('Kategori baru', 'New category')
          : context.t('Ubah kategori', 'Edit category'),
      values: () => (_name.text, _icon),
      onSave: _save,
      children: [
        const SizedBox(height: 8),
        InputField(
          label: context.t('Nama kategori', 'Category name'),
          controller: _name,
          autofocus: _old == null,
          check: (text) => text.isEmpty
              ? context.t(
                  'Isi namanya, misalnya Bensin',
                  'Enter a name, for example Fuel',
                )
              : null,
        ),
        const SizedBox(height: 28),
        Text(
          context.t('Gambar', 'Picture'),
          style: TextTheme.of(context).bodyLarge,
        ),
        const SizedBox(height: 10),
        GridView.extent(
          maxCrossAxisExtent: 76,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final MapEntry(key: key, value: image)
                in categoryIcons.entries)
              IconButton.outlined(
                isSelected: key == _icon,
                style: key == _icon ? picked : null,
                tooltip: _iconName(context, key),
                iconSize: 28,
                onPressed: () {
                  closeKeyboard();
                  setState(() => _icon = key);
                },
                icon: Icon(image),
              ),
          ],
        ),
        if (_old != null) ...[
          const SizedBox(height: 20),
          DeleteButton(
            label: context.t('Hapus kategori', 'Delete category'),
            onPressed: _delete,
          ),
        ],
      ],
    );
  }

  /// Sebutan gambar untuk pembaca layar.
  String _iconName(BuildContext context, String key) => switch (key) {
    'coffee' => context.t('Kopi', 'Coffee'),
    'fuel' => context.t('Bensin', 'Fuel'),
    'clothes' => context.t('Pakaian', 'Clothes'),
    'phone' => context.t('HP', 'Phone'),
    'home' => context.t('Rumah', 'Home'),
    'repair' => context.t('Perbaikan', 'Repairs'),
    'travel' => context.t('Liburan', 'Travel'),
    'sport' => context.t('Olahraga', 'Sport'),
    'child' => context.t('Anak', 'Children'),
    'pet' => context.t('Hewan', 'Pets'),
    'charity' => context.t('Sedekah', 'Charity'),
    _ => context.store.categoryName(Category(name: '', icon: key)),
  };
}
