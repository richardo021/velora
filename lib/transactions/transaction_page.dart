import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../accounts/accounts_page.dart';
import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../recurring/recurring.dart';
import 'category.dart';
import 'labels.dart';
import '../debts/debt_form.dart';
import 'pick_method.dart';
import 'record_kinds.dart';
import 'transaction.dart';

/// Mencatat pengeluaran, pemasukan, atau perpindahan uang.
class TransactionPage extends StatefulWidget {
  const TransactionPage({
    super.key,
    this.kind = Kind.expense,
    this.transaction,
    this.recurring,
    this.amount = 0,
  });

  /// Jenis catatan baru yang pertama ditawarkan.
  final Kind kind;

  /// Transaksi yang diubah, atau isian awal bila belum punya id.
  final Transaction? transaction;

  /// Transaksi rutin yang sedang dicatat.
  final Recurring? recurring;

  /// Jumlah yang sudah diisi di halaman utang, sebelum jenisnya diganti.
  final int amount;

  @override
  State<TransactionPage> createState() => _TransactionPageState();
}

class _TransactionPageState extends State<TransactionPage> {
  late final _start =
      widget.transaction ??
      widget.recurring?.toTransaction(widget.recurring!.next);
  late Kind _kind = _start?.kind ?? widget.kind;
  late final _amount = TextEditingController(
    text: moneyInput(_start?.amount ?? widget.amount),
  );
  late final _note = TextEditingController(text: _start?.note);
  late DateTime _date = _start?.date ?? context.store.today;
  late int? _categoryId = _start?.categoryId;
  late final _last = context.store.lastUsed(_kind);
  late int _accountId = _start?.fromId ?? _start?.toId ?? _last.accountId;
  late Method _method = _start?.method ?? _last.method;

  /// Hanya untuk transfer.
  late int? _toId = _kind == Kind.transfer ? _start?.toId : null;

  bool get _isTransfer => _kind == Kind.transfer;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _useKind(Kind kind) {
    if (kind == _kind) return;
    final store = context.store;
    setState(() {
      _kind = kind;
      _categoryId = null;
      if (_start == null) {
        final last = store.lastUsed(kind);
        _accountId = last.accountId;
        _method = last.method;
      } else {
        // Yang diperbaiki hanya jenisnya, jadi akunnya tidak ikut berganti.
        _method = Method.usualFor(store.account(_accountId).kind, kind);
      }
    });
  }

  Future<void> _pickAccount({bool target = false}) async {
    final store = context.store;
    final id = await pickAccount(
      context,
      title: target ? _targetLabel : _accountLabel,
      value: target ? _toId : _accountId,
      withGoals: _isTransfer,
    );
    if (id == null) return;
    setState(() {
      if (target) {
        _toId = id;
      } else {
        _accountId = id;
        _method = Method.usualFor(store.account(id).kind, _kind);
      }
    });
  }

  Future<void> _pickMethod() async {
    final method = await pickMethod(context, _kind, _method);
    if (method != null) setState(() => _method = method);
  }

  Future<void> _pickDate() async {
    final date = await pickDate(
      context,
      title: context.t('Tanggal', 'Date'),
      initial: _date,
    );
    if (date != null) setState(() => _date = date);
  }

  String get _accountLabel => switch (_kind) {
    Kind.income => context.t('Masuk ke', 'Goes to'),
    Kind.transfer => context.t('Dari', 'From'),
    _ => context.t('Dibayar dari', 'Paid from'),
  };

  String get _targetLabel => context.t('Ke', 'To');

  String? _save() {
    final store = context.store;
    final income = _kind == Kind.income;
    final amount = parseMoney(_amount.text);
    if (!income && !hasMoney(context, _accountId, amount, except: _start?.id)) {
      return null;
    }
    final transaction = Transaction(
      id: _start?.id,
      kind: _kind,
      amount: amount,
      date: _date,
      fromId: income ? null : _accountId,
      toId: income ? _accountId : _toId,
      categoryId: _isTransfer ? null : _categoryId,
      method: _isTransfer ? Method.cash : _method,
      note: _note.text.trim(),
      // Dari struk yang barangnya tidak terbaca.
      discount: _start?.discount ?? 0,
      tax: _start?.tax ?? 0,
    );
    if (widget.recurring case final recurring?) {
      store.recordRecurring(recurring, transaction);
    } else {
      store.saveTransaction(transaction);
    }
    final name = Labels(store).kind(transaction);
    final shown = rupiah(amount);
    return context.t('$name $shown tersimpan', '$name $shown saved');
  }

  void _delete() {
    final labels = Labels(context.store);
    final t = _start!;
    askToDelete(
      context,
      title: context.t('Hapus catatan ini?', 'Delete this record?'),
      body: context.t(
        '${labels.title(t)} ${rupiah(t.amount)} akan dihapus dan tidak bisa '
            'kembali.',
        '${labels.title(t)}, ${rupiah(t.amount)}, will be deleted for good.',
      ),
      news: context.t('Catatan sudah dihapus', 'Record deleted'),
      delete: () {
        context.store.deleteTransaction(t.id!);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final accounts = store.allAccounts;
    final categories = store.allCategories;
    final isNew = _start?.id == null;
    String accountName(int? id) => id == null
        ? context.t('Pilih', 'Choose')
        : store.accountName(accounts[id]!);
    return FormPage(
      title: !isNew
          ? context.t('Ubah catatan', 'Edit record')
          : _isTransfer && _start != null
          ? Labels(store).kind(_start)
          : widget.recurring != null && _kind == Kind.expense
          ? context.t('Bayar', 'Pay')
          : context.t('Catat', 'Add record'),
      values: () => (
        (_kind, _amount.text, _categoryId, _date),
        (_accountId, _toId, _method, _note.text),
      ),
      onSave: _save,
      children: [
        // Isian yang sudah disiapkan sudah pasti jenisnya.
        if (_start == null) ...[
          RecordKinds(
            value: Entry.of(_kind),
            onPick: (entry) => entry.isDebt
                ? swapPage(
                    context,
                    DebtForm(
                      lent: entry == Entry.lend,
                      amount: parseMoney(_amount.text),
                      allKinds: true,
                    ),
                  )
                : _useKind(entry.kind),
          ),
          const SizedBox(height: 28),
        ] else if (!isNew) ...[
          Choices(
            values: const [Kind.expense, Kind.income, Kind.transfer],
            value: _kind,
            name: (kind) => switch (kind) {
              Kind.expense => context.t('Pengeluaran', 'Expense'),
              Kind.income => context.t('Pemasukan', 'Income'),
              _ => 'Transfer',
            },
            onPick: _useKind,
          ),
          const SizedBox(height: 28),
        ],
        InputField(
          label: context.t('Jumlah', 'Amount'),
          controller: _amount,
          kind: FieldKind.money,
          autofocus: isNew && _amount.text.isEmpty,
          check: (text) => parseMoney(text) > 0
              ? null
              : context.t(
                  'Isi jumlahnya, misalnya 50.000',
                  'Enter the amount, for example 50.000',
                ),
        ),
        const SizedBox(height: 24),
        if (!_isTransfer) ...[
          Choices(
            // Pilihan yang belum benar tidak terbawa saat jenisnya diganti.
            key: ValueKey(_kind),
            label: context.t('Kategori', 'Category'),
            values: {
              for (final category in store.categories(
                income: _kind == Kind.income,
              ))
                category.id!,
              // Yang sudah dihapus tetap tampil di catatan yang memakainya.
              ?_categoryId,
            },
            value: _categoryId,
            name: (id) => store.categoryName(categories[id]!),
            icon: (id) => categoryIcon(categories[id]!.icon),
            missing: context.t('Pilih kategorinya', 'Choose a category'),
            onPick: (id) => setState(() => _categoryId = id),
          ),
          const SizedBox(height: 24),
        ],
        CardList(
          children: [
            PickRow(
              label: context.t('Tanggal', 'Date'),
              value: store.dayLabel(_date),
              onTap: _pickDate,
            ),
            PickRow(
              label: _accountLabel,
              value: accountName(_accountId),
              onTap: _pickAccount,
            ),
            if (_isTransfer)
              PickRow(
                label: _targetLabel,
                value: accountName(_toId),
                onTap: () => _pickAccount(target: true),
                check: () => _toId == null
                    ? context.t(
                        'Pilih ke mana uangnya dipindahkan',
                        'Choose where the money goes',
                      )
                    : _toId == _accountId
                    ? context.t(
                        'Pilih akun yang berbeda dari asalnya',
                        'Choose a different account',
                      )
                    : null,
              )
            else
              PickRow(
                label: methodLabel(context, _kind),
                value: store.methodName(_method),
                onTap: _pickMethod,
              ),
          ],
        ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Keterangan', 'Note'),
          hint: context.t('Boleh kosong', 'Optional'),
          controller: _note,
        ),
        if (!isNew) ...[
          const SizedBox(height: 16),
          DeleteButton(
            label: context.t('Hapus catatan', 'Delete record'),
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}
