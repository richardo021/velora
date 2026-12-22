import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../accounts/accounts_page.dart';
import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/preferences.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/record_kinds.dart';
import '../transactions/transaction.dart';
import '../transactions/transaction_page.dart';
import 'debt.dart';

/// Mencatat atau mengubah utang dan piutang.
class DebtForm extends StatefulWidget {
  const DebtForm({
    super.key,
    this.debt,
    this.lent = false,
    this.amount = 0,
    this.allKinds = false,
  });

  final Debt? debt;

  /// Untuk catatan baru: piutang, bukan utang.
  final bool lent;

  /// Jumlah yang sudah diisi di halaman catatan, sebelum jenisnya diganti.
  final int amount;

  /// Dibuka dari halaman catatan, jadi kelima jenis catatan bisa dipilih.
  /// Dari halaman utang, hanya utang dan piutang.
  final bool allKinds;

  @override
  State<DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends State<DebtForm> {
  /// Pilihan selain nomor akun.
  static const _noAccount = 0;

  late final _old = widget.debt;
  late bool _lent = _old?.lent ?? widget.lent;
  late final _person = TextEditingController(text: _old?.person);
  late final _amount = TextEditingController(
    text: moneyInput(_old?.amount ?? widget.amount),
  );
  late final _note = TextEditingController(text: _old?.note);
  late DateTime _date = _old?.date ?? context.store.today;
  late DateTime? _due = _old?.due;
  late int _account = _old == null
      ? context.store.lastUsed(Kind.expense).accountId
      : _old.accountId ?? _noAccount;

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _save() {
    final store = context.store;
    final debt = Debt(
      id: _old?.id,
      lent: _lent,
      person: _person.text.trim(),
      amount: parseMoney(_amount.text),
      date: _date,
      due: _due,
      note: _note.text.trim(),
      accountId: _account == _noAccount ? null : _account,
    );
    final from = debt.lent ? debt.accountId : null;
    final old = _old == null ? null : store.debtMoney(_old);
    if (from != null &&
        !hasMoney(context, from, debt.amount, except: old?.id)) {
      return null;
    }
    store.saveDebt(debt);
    return _lent
        ? context.t(
            'Piutang ${debt.person} tersimpan',
            'Money lent to ${debt.person} saved',
          )
        : context.t(
            'Utang ke ${debt.person} tersimpan',
            'Debt to ${debt.person} saved',
          );
  }

  Future<void> _pickDate() async {
    final date = await pickDate(
      context,
      title: context.t('Tanggal pinjam', 'Date borrowed'),
      initial: _date,
    );
    if (date != null) setState(() => _date = date);
  }

  Future<void> _pickDue() async {
    final today = context.store.today;
    final date = await pickDate(
      context,
      title: context.t('Jatuh tempo', 'Due date'),
      initial: _due ?? today,
      last: farAhead(today),
    );
    if (date != null) setState(() => _due = date);
  }

  Future<void> _pickAccount() async {
    final store = context.store;
    final accounts = store.allAccounts;
    final id = await pickOne(
      context,
      title: _accountLabel,
      values: [for (final a in store.accounts) a.id!, _noAccount],
      value: _account,
      name: _accountName,
      detail: (id) => id == _noAccount
          ? context.t('Untuk utang lama', 'For an old debt')
          : store.shownBalance(accounts[id]!.balance),
      icon: (id) =>
          id == _noAccount ? Icons.block : accountIcon(accounts[id]!.kind),
    );
    if (id != null) setState(() => _account = id);
  }

  String get _accountLabel => _lent
      ? context.t('Uangnya dari', 'Money from')
      : context.t('Uangnya masuk ke', 'Money goes to');

  String _accountName(int id) => id == _noAccount
      ? context.t('Jangan ubah saldo', 'Do not change balances')
      : context.store.accountName(context.store.allAccounts[id]!);

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final paid = _old?.paid ?? 0;
    return FormPage(
      title: _old == null
          ? widget.allKinds
                ? context.t('Catat', 'Add record')
                : context.t('Utang piutang', 'New debt')
          : context.t('Ubah catatan', 'Edit record'),
      values: () => (
        (_lent, _person.text, _amount.text, _note.text),
        (_date, _due, _account),
      ),
      onSave: _save,
      children: [
        if (_old == null) ...[
          RecordKinds(
            value: _lent ? Entry.lend : Entry.borrow,
            debtsOnly: !widget.allKinds,
            onPick: (entry) => entry.isDebt
                ? setState(() => _lent = entry == Entry.lend)
                : swapPage(
                    context,
                    TransactionPage(
                      kind: entry.kind,
                      amount: parseMoney(_amount.text),
                    ),
                  ),
          ),
          const SizedBox(height: 28),
        ] else
          const SizedBox(height: 8),
        InputField(
          label: _lent
              ? context.t('Nama peminjam', 'Who borrows')
              : context.t('Pinjam dari siapa', 'Who you borrow from'),
          controller: _person,
          last: false,
          check: (text) => text.isEmpty
              ? context.t(
                  'Isi namanya, misalnya Budi',
                  'Enter a name, for example Budi',
                )
              : null,
        ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Jumlah', 'Amount'),
          controller: _amount,
          kind: FieldKind.money,
          check: (text) => parseMoney(text) == 0
              ? context.t(
                  'Isi jumlahnya, misalnya 500.000',
                  'Enter the amount, for example 500.000',
                )
              : parseMoney(text) < paid
              ? context.t(
                  'Sudah dibayar ${rupiah(paid)}, jadi tidak bisa kurang dari '
                      'itu',
                  '${rupiah(paid)} is already paid, so it cannot be less',
                )
              : null,
        ),
        const SizedBox(height: 24),
        CardList(
          children: [
            PickRow(
              label: context.t('Tanggal pinjam', 'Date borrowed'),
              value: store.dayLabel(_date),
              onTap: _pickDate,
            ),
            PickRow(
              label: context.t('Jatuh tempo', 'Due date'),
              value: _due == null
                  ? context.t('Tidak ada', 'None')
                  : store.dayLabel(_due!),
              onTap: _pickDue,
            ),
            PickRow(
              label: _accountLabel,
              value: _accountName(_account),
              onTap: _pickAccount,
            ),
          ],
        ),
        if (_due != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _due = null),
              child: Text(context.t('Hapus jatuh tempo', 'Remove due date')),
            ),
          ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Keterangan', 'Note'),
          hint: context.t('Boleh kosong', 'Optional'),
          controller: _note,
        ),
      ],
    );
  }
}

/// Mencatat pembayaran, boleh sebagian.
class PaymentForm extends StatefulWidget {
  const PaymentForm({super.key, required this.debt});

  final Debt debt;

  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  late final _amount = TextEditingController(
    text: moneyInput(widget.debt.left),
  );
  late DateTime _date = context.store.today;
  late int _account = context.store.lastUsed(Kind.expense).accountId;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String? _save() {
    final amount = parseMoney(_amount.text);
    if (!widget.debt.lent && !hasMoney(context, _account, amount)) return null;
    context.store.payDebt(
      widget.debt.id!,
      amount: amount,
      date: _date,
      accountId: _account,
    );
    final left = widget.debt.left - amount;
    return left == 0
        ? context.t('Lunas! Pembayaran tersimpan', 'Paid off! Payment saved')
        : context.t(
            'Pembayaran tersimpan, sisa ${rupiah(left)}',
            'Payment saved, ${rupiah(left)} left',
          );
  }

  Future<void> _pickDate() async {
    final date = await pickDate(
      context,
      title: context.t('Tanggal bayar', 'Payment date'),
      initial: _date,
    );
    if (date != null) setState(() => _date = date);
  }

  String get _accountLabel => widget.debt.lent
      ? context.t('Masuk ke', 'Goes to')
      : context.t('Dibayar dari', 'Paid from');

  Future<void> _pickAccount() async {
    final id = await pickAccount(
      context,
      title: _accountLabel,
      value: _account,
    );
    if (id != null) setState(() => _account = id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final left = widget.debt.left;
    return FormPage(
      title: context.t('Pembayaran', 'Payment'),
      values: () => (_amount.text, _date, _account),
      onSave: _save,
      children: [
        MoneyText(
          context.t(
            'Sisa ${rupiah(left)}. Boleh dibayar sebagian.',
            '${rupiah(left)} left. You can pay part of it.',
          ),
          style: TextTheme.of(context).bodyLarge,
        ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Jumlah dibayar', 'Amount paid'),
          controller: _amount,
          kind: FieldKind.money,
          check: (text) => parseMoney(text) == 0
              ? context.t(
                  'Isi jumlahnya, misalnya 100.000',
                  'Enter the amount, for example 100.000',
                )
              : parseMoney(text) > left
              ? context.t(
                  'Sisanya hanya ${rupiah(left)}',
                  'Only ${rupiah(left)} is left',
                )
              : null,
        ),
        const SizedBox(height: 24),
        CardList(
          children: [
            PickRow(
              label: context.t('Tanggal', 'Date'),
              value: store.dayLabel(_date),
              onTap: _pickDate,
            ),
            PickRow(
              label: _accountLabel,
              value: store.accountName(store.allAccounts[_account]!),
              onTap: _pickAccount,
            ),
          ],
        ),
      ],
    );
  }
}
