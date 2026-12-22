import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../accounts/accounts_page.dart';
import '../core/app_scope.dart';
import '../core/edit_sheet.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/category.dart';
import '../transactions/labels.dart';
import '../transactions/pick_method.dart';
import '../transactions/transaction.dart';
import 'receipt.dart';

/// Isi satu struk, baik yang baru dibaca maupun yang sudah disimpan. Setiap
/// bagian bisa ditekan untuk diperbaiki.
class ReceiptPage extends StatefulWidget {
  const ReceiptPage({
    super.key,
    required this.receipt,
    this.transaction,
    this.photo,
    this.dateFound = true,
    this.totalFound = true,
  });

  final Receipt receipt;

  /// Catatan tempat struk ini sudah disimpan.
  final Transaction? transaction;

  /// Hanya ada untuk struk yang baru difoto.
  final String? photo;
  final bool dateFound;
  final bool totalFound;

  @override
  State<ReceiptPage> createState() => _ReceiptPageState();
}

class _ReceiptPageState extends State<ReceiptPage> {
  late final _old = widget.transaction;
  late Receipt _receipt = widget.receipt;
  late bool _dateUnsure = !widget.dateFound;
  late bool _totalUnsure = !widget.totalFound;
  late int _categoryId = _old?.categoryId ?? _usualCategory;
  late final _last = context.store.lastUsed(Kind.expense);
  late int _accountId = _old?.fromId ?? _last.accountId;
  late Method _method = _old?.method ?? _last.method;

  int get _usualCategory {
    final categories = context.store.categories();
    return categories
        .firstWhere((c) => c.icon == 'shopping', orElse: () => categories.first)
        .id!;
  }

  void _change(Receipt next) => setState(() => _receipt = next);

  Future<void> _editStore() async {
    final values = await showEditSheet(
      context,
      title: context.t('Ubah toko', 'Edit store'),
      fields: [
        (
          label: context.t('Nama toko', 'Store name'),
          value: _receipt.store,
          kind: FieldKind.text,
          check: null,
        ),
      ],
    );
    if (values != null) _change(_receipt.copyWith(store: values[0]));
  }

  Future<void> _editDate() async {
    final date = await pickDate(
      context,
      title: context.t('Tanggal', 'Date'),
      initial: _receipt.date,
    );
    if (date == null) return;
    _dateUnsure = false;
    _change(_receipt.copyWith(date: date));
  }

  /// [index] kosong berarti barang baru.
  Future<void> _editItem([int? index]) async {
    final item = index == null ? null : _receipt.items[index];
    final values = await showEditSheet(
      context,
      title: item == null
          ? context.t('Tambah barang', 'Add item')
          : context.t('Ubah barang', 'Edit item'),
      fields: [
        (
          label: context.t('Nama barang', 'Item name'),
          value: item?.name ?? '',
          kind: FieldKind.text,
          check: null,
        ),
        (
          label: context.t('Jumlah', 'Quantity'),
          value: formatQty(item?.qty ?? 1),
          kind: FieldKind.quantity,
          check: (text) => (parseQty(text) ?? 0) > 0
              ? null
              : context.t(
                  'Isi jumlahnya, misalnya 2',
                  'Enter the quantity, for example 2',
                ),
        ),
        (
          label: context.t('Harga satuan', 'Price each'),
          value: item == null ? '' : formatQty(item.price.toDouble()),
          kind: FieldKind.money,
          check: (text) => text.isEmpty
              ? context.t(
                  'Isi harganya, misalnya 5.000',
                  'Enter the price, for example 5.000',
                )
              : null,
        ),
      ],
      summary: (values) {
        final next = _itemFrom(values);
        if (next == null) return null;
        final total = rupiah(next.total);
        return context.t('Jumlah harga: $total', 'Item total: $total');
      },
      deletion: index == null
          ? null
          : (
              label: context.t('Hapus barang', 'Delete item'),
              action: () => _change(
                _receipt.copyWith(items: [..._receipt.items]..removeAt(index)),
              ),
            ),
    );
    final next = values == null ? null : _itemFrom(values);
    if (next == null) return;
    final items = [..._receipt.items];
    index == null ? items.add(next) : items[index] = next;
    _change(_receipt.copyWith(items: items));
  }

  ReceiptItem? _itemFrom(List<String> values) => switch (parseQty(values[1])) {
    final qty? when values[2].isNotEmpty => ReceiptItem(
      name: values[0].isEmpty ? context.t('Barang', 'Item') : values[0],
      qty: qty,
      price: parseMoney(values[2]),
    ),
    _ => null,
  };

  /// Mengembalikan null bila dibatalkan.
  Future<int?> _askMoney(
    String title,
    String label,
    int amount, {
    String? Function(String text)? check,
  }) async {
    final values = await showEditSheet(
      context,
      title: title,
      fields: [
        (
          label: label,
          value: moneyInput(amount),
          kind: FieldKind.money,
          check: check,
        ),
      ],
    );
    return values == null ? null : parseMoney(values[0]);
  }

  Future<void> _editDiscount() async {
    final amount = await _askMoney(
      context.t('Ubah diskon', 'Edit discount'),
      context.t('Jumlah diskon', 'Discount amount'),
      _receipt.discount,
    );
    if (amount != null) _change(_receipt.copyWith(discount: amount));
  }

  Future<void> _editTax() async {
    final amount = await _askMoney(
      context.t('Ubah pajak dan layanan', 'Edit tax and service'),
      context.t('Pajak dan layanan', 'Tax and service'),
      _receipt.tax,
    );
    if (amount != null) _change(_receipt.copyWith(tax: amount));
  }

  Future<void> _editTotal() async {
    final amount = await _askMoney(
      context.t('Berapa total belanjanya?', 'What is the total?'),
      context.t('Total belanja', 'Total'),
      _receipt.total,
      check: (text) => parseMoney(text) > 0
          ? null
          : context.t(
              'Isi total belanja, misalnya 50.000',
              'Enter the total, for example 50.000',
            ),
    );
    if (amount != null) _useTotal(amount);
  }

  void _useTotal(int amount) {
    _totalUnsure = false;
    _change(_receipt.copyWith(total: amount));
  }

  Future<void> _pickCategory() async {
    final store = context.store;
    final categories = store.allCategories;
    final id = await pickOne(
      context,
      title: context.t('Kategori', 'Category'),
      values: [for (final category in store.categories()) category.id!],
      value: _categoryId,
      name: (id) => store.categoryName(categories[id]!),
      icon: (id) => categoryIcon(categories[id]!.icon),
    );
    if (id != null) setState(() => _categoryId = id);
  }

  Future<void> _pickAccount() async {
    final store = context.store;
    final id = await pickAccount(
      context,
      title: context.t('Dibayar dari', 'Paid from'),
      value: _accountId,
    );
    if (id == null) return;
    setState(() {
      _accountId = id;
      _method = Method.usualFor(store.account(id).kind, Kind.expense);
    });
  }

  Future<void> _pickMethod() async {
    final method = await pickMethod(context, Kind.expense, _method);
    if (method != null) setState(() => _method = method);
  }

  String? _save() {
    if (_receipt.total <= 0) {
      _editTotal();
      return null;
    }
    if (!hasMoney(context, _accountId, _receipt.total, except: _old?.id)) {
      return null;
    }
    context.store.saveTransaction(
      Transaction(
        id: _old?.id,
        kind: Kind.expense,
        amount: _receipt.total,
        date: _receipt.date,
        fromId: _accountId,
        categoryId: _categoryId,
        method: _method,
        note: _receipt.store,
        discount: _receipt.discount,
        tax: _receipt.tax,
      ),
      items: _receipt.items,
    );
    final total = rupiah(_receipt.total);
    return context.t('Belanja $total tersimpan', 'Receipt of $total saved');
  }

  void _delete() {
    final total = rupiah(widget.receipt.total);
    final store = widget.receipt.store;
    askToDelete(
      context,
      title: context.t('Hapus catatan ini?', 'Delete this record?'),
      body: context.t(
        'Belanja $store $total akan dihapus dan tidak bisa kembali.',
        'The $store receipt of $total will be deleted for good.',
      ),
      news: context.t('Catatan sudah dihapus', 'Record deleted'),
      delete: () {
        context.store.deleteTransaction(_old!.id!);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return FormPage(
      title: _old == null
          ? context.t('Periksa struk', 'Check receipt')
          : context.t('Rincian belanja', 'Receipt'),
      unsaved: _old == null,
      values: () => (_receipt, _categoryId, _accountId, _method),
      onSave: _save,
      total: _receipt.total,
      children: [
        if (widget.photo case final photo?) ...[
          _readingNews(),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => push<void>(context, _PhotoPage(photo)),
              icon: const Icon(Icons.image_outlined),
              label: Text(context.t('Lihat foto struk', 'See the photo')),
            ),
          ),
          const SizedBox(height: 8),
        ],
        _paper(context),
        const SizedBox(height: 16),
        CardList(
          children: [
            PickRow(
              label: context.t('Kategori', 'Category'),
              value: store.categoryName(store.allCategories[_categoryId]!),
              onTap: _pickCategory,
            ),
            PickRow(
              label: context.t('Dibayar dari', 'Paid from'),
              value: store.accountName(store.allAccounts[_accountId]!),
              onTap: _pickAccount,
            ),
            PickRow(
              label: methodLabel(context, Kind.expense),
              value: store.methodName(_method),
              onTap: _pickMethod,
            ),
          ],
        ),
        if (_old != null) ...[
          const SizedBox(height: 16),
          DeleteButton(
            label: context.t('Hapus catatan', 'Delete record'),
            onPressed: _delete,
          ),
        ],
      ],
    );
  }

  Widget _readingNews() {
    final doubts = [
      if (_dateUnsure)
        context.t(
          'Tanggal tidak terbaca, jadi diisi tanggal hari ini.',
          'The date could not be read, so today is used.',
        ),
      if (_totalUnsure)
        context.t(
          'Total tidak terbaca, jadi dihitung dari daftar barang.',
          'The total could not be read, so it is added up from the items.',
        ),
      if (_receipt.items.isEmpty)
        context.t(
          'Daftar barang tidak terbaca. Anda bisa menambahkannya, atau '
              'langsung menyimpan totalnya.',
          'The items could not be read. You can add them, or just save the '
              'total.',
        ),
      if (!_receipt.addsUp)
        context.t(
          'Harga barang bila dijumlah berbeda dengan total.',
          'The items do not add up to the total.',
        ),
    ];
    return doubts.isEmpty
        ? Message(
            mood: Mood.good,
            title: context.t('Struk berhasil dibaca', 'Receipt read'),
            body: context.t(
              'Periksa isinya, lalu tekan Simpan.',
              'Check it, then tap Save.',
            ),
          )
        : Message(
            mood: Mood.check,
            title: context.t(
              'Struk berhasil dibaca, tetapi perlu diperiksa',
              'Receipt read, but please check it',
            ),
            body: doubts.join('\n'),
          );
  }

  Widget _paper(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final expected = rupiah(_receipt.expectedTotal);
    return Paper(
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Line(
              label: context.t('Toko', 'Store'),
              title: _receipt.store.isEmpty
                  ? context.t('Belum diisi', 'Not filled in')
                  : _receipt.store,
              onTap: _editStore,
            ),
            _Line(
              label: context.t('Tanggal', 'Date'),
              title: context.store.fullDate(_receipt.date),
              onTap: _editDate,
            ),
            const DashedLine(),
            for (final (i, item) in _receipt.items.indexed)
              _Line(
                title: item.name,
                item: item,
                amount: item.total,
                onTap: () => _editItem(i),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _editItem,
                  icon: const Icon(Icons.add),
                  label: Text(context.t('Tambah barang', 'Add item')),
                ),
              ),
            ),
            const DashedLine(),
            _Line(
              title: context.t('Diskon', 'Discount'),
              amount: -_receipt.discount,
              onTap: _editDiscount,
            ),
            _Line(
              title: context.t('Pajak dan layanan', 'Tax and service'),
              note: _receipt.taxIncluded
                  ? context.t(
                      'Sudah termasuk di harga barang',
                      'Already in the item prices',
                    )
                  : null,
              amount: _receipt.tax,
              onTap: _editTax,
            ),
            const DashedLine(),
            _Line(
              title: 'Total',
              amount: _receipt.total,
              big: true,
              onTap: _editTotal,
            ),
            if (!_receipt.addsUp)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  cardSide(context),
                  4,
                  cardSide(context),
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    MoneyText(
                      context.t(
                        'Menurut daftar barang, totalnya $expected.',
                        'The items add up to $expected.',
                      ),
                      style: text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _useTotal(_receipt.expectedTotal),
                      child: MoneyText(
                        context.t('Pakai $expected', 'Use $expected'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Satu bagian struk yang bisa ditekan untuk diperbaiki.
class _Line extends StatelessWidget {
  const _Line({
    this.label,
    required this.title,
    this.item,
    this.note,
    this.amount,
    this.big = false,
    required this.onTap,
  });

  final String? label;
  final String title;
  final ReceiptItem? item;
  final String? note;
  final int? amount;
  final bool big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final muted = text.bodyMedium?.copyWith(color: colors.onSurfaceVariant);
    final strong = big ? text.titleLarge : text.titleMedium;
    return TapRow(
      onTap: onTap,
      child: Sides(
        left: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            if (label case final label?) Text(label, style: muted),
            Text(title, style: strong),
            if (item case final item?)
              Text(
                '${formatQty(item.qty)} × ${rupiah(item.price)}',
                semanticsLabel: context.t(
                  '${formatQty(item.qty)} kali ${item.price} rupiah',
                  '${formatQty(item.qty)} times ${item.price} rupiah',
                ),
                style: muted,
              ),
            if (note case final note?) Text(note, style: muted),
          ],
        ),
        right: Column(
          crossAxisAlignment: isCramped(context)
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.end,
          spacing: 4,
          children: [
            if (amount case final amount?)
              Money(
                amount,
                style: strong?.copyWith(fontWeight: FontWeight.w600),
              ),
            Text(
              context.t('Ubah', 'Edit'),
              style: text.bodyMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoPage extends StatelessWidget {
  const _PhotoPage(this.path);

  final String path;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('Foto struk', 'Receipt photo'))),
    body: InteractiveViewer(
      maxScale: 6,
      child: Center(
        child: Image.file(
          File(path),
          semanticLabel: context.t('Foto struk Anda', 'Your receipt photo'),
        ),
      ),
    ),
  );
}
