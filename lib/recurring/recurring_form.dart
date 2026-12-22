import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../accounts/accounts_page.dart';
import '../core/app_scope.dart';
import '../core/dates.dart';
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
import 'recurring.dart';
import 'recurring_page.dart';

/// Membuat atau mengubah transaksi rutin.
class RecurringForm extends StatefulWidget {
  const RecurringForm({super.key, this.recurring});

  final Recurring? recurring;

  @override
  State<RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<RecurringForm> {
  late final _old = widget.recurring;
  late bool _income = _old?.income ?? false;
  late final _name = TextEditingController(text: _old?.name);
  late final _amount = TextEditingController(
    text: moneyInput(_old?.amount ?? 0),
  );
  late int? _categoryId = _old?.categoryId;
  late Period _every = _old?.every ?? Period.month;
  late DateTime _next = _old?.next ?? context.store.today;
  late final _last = context.store.lastUsed(_kind);
  late int _account = _old?.accountId ?? _last.accountId;
  late Method _method = _old?.method ?? _last.method;

  Kind get _kind => _income ? Kind.income : Kind.expense;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  String _save() {
    final name = _name.text.trim();
    final sameSchedule = _old?.next == _next && _old?.every == _every;
    context.store.saveRecurring(
      Recurring(
        id: _old?.id,
        income: _income,
        name: name,
        amount: parseMoney(_amount.text),
        accountId: _account,
        categoryId: _categoryId!,
        method: _method,
        every: _every,
        // Jadwal lama dilanjutkan dari awalnya, supaya tanggal 31 tidak
        // menjadi 28 setelah melewati Februari.
        start: sameSchedule ? _old!.start : _next,
        count: sameSchedule ? _old!.count : 0,
      ),
    );
    return context.t('$name tersimpan', '$name saved');
  }

  void _useIncome(bool income) {
    if (income == _income) return;
    final store = context.store;
    setState(() {
      _income = income;
      _categoryId = null;
      _method = Method.usualFor(store.account(_account).kind, _kind);
    });
  }

  Future<void> _pickNext() async {
    final today = context.store.today;
    final date = await pickDate(
      context,
      title: context.t('Tanggal berikutnya', 'Next date'),
      initial: _next,
      last: farAhead(today),
    );
    if (date != null) setState(() => _next = date);
  }

  String get _accountLabel => _income
      ? context.t('Masuk ke', 'Goes to')
      : context.t('Dibayar dari', 'Paid from');

  Future<void> _pickAccount() async {
    final store = context.store;
    final id = await pickAccount(
      context,
      title: _accountLabel,
      value: _account,
    );
    if (id == null) return;
    setState(() {
      _account = id;
      _method = Method.usualFor(store.account(id).kind, _kind);
    });
  }

  Future<void> _pickMethod() async {
    final method = await pickMethod(context, _kind, _method);
    if (method != null) setState(() => _method = method);
  }

  void _delete() {
    final name = _old!.name;
    askToDelete(
      context,
      title: context.t('Hapus $name?', 'Delete $name?'),
      body: context.t(
        'Anda tidak diingatkan lagi. Catatan yang sudah ada tidak berubah.',
        'You will not be reminded anymore. Past records do not change.',
      ),
      news: context.t('$name sudah dihapus', '$name deleted'),
      delete: () {
        context.store.deleteRecurring(_old.id!);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final categories = store.allCategories;
    return FormPage(
      title: _old == null
          ? context.t('Rutin baru', 'New recurring')
          : context.t('Ubah rutin', 'Edit recurring'),
      values: () => (
        (_income, _name.text, _amount.text, _categoryId),
        (_every, _next, _account, _method),
      ),
      onSave: _save,
      children: [
        Choices(
          values: const [false, true],
          value: _income,
          name: (income) => income
              ? context.t('Pemasukan', 'Income')
              : context.t('Pengeluaran', 'Expense'),
          onPick: _useIncome,
        ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Nama', 'Name'),
          controller: _name,
          last: false,
          check: (text) => text.isNotEmpty
              ? null
              : _income
              ? context.t(
                  'Isi namanya, misalnya Gaji',
                  'Enter a name, for example Salary',
                )
              : context.t(
                  'Isi namanya, misalnya Listrik',
                  'Enter a name, for example Electricity',
                ),
        ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Jumlah', 'Amount'),
          controller: _amount,
          kind: FieldKind.money,
          check: (text) => parseMoney(text) > 0
              ? null
              : context.t(
                  'Isi jumlahnya, misalnya 350.000',
                  'Enter the amount, for example 350.000',
                ),
        ),
        const SizedBox(height: 24),
        Choices(
          key: ValueKey(_income),
          label: context.t('Kategori', 'Category'),
          values: {
            for (final c in store.categories(income: _income)) c.id!,
            // Yang sudah dihapus tetap tampil selama masih dipakai di sini.
            ?_categoryId,
          },
          value: _categoryId,
          name: (id) => store.categoryName(categories[id]!),
          icon: (id) => categoryIcon(categories[id]!.icon),
          missing: context.t('Pilih kategorinya', 'Choose a category'),
          onPick: (id) => setState(() => _categoryId = id),
        ),
        const SizedBox(height: 24),
        Choices(
          label: context.t('Seberapa sering?', 'How often?'),
          values: Period.values,
          value: _every,
          name: store.everyName,
          onPick: (every) => setState(() => _every = every),
        ),
        const SizedBox(height: 24),
        CardList(
          children: [
            PickRow(
              label: context.t('Tanggal berikutnya', 'Next date'),
              value: store.dayLabel(_next),
              onTap: _pickNext,
            ),
            PickRow(
              label: _accountLabel,
              value: store.accountName(store.allAccounts[_account]!),
              onTap: _pickAccount,
            ),
            PickRow(
              label: methodLabel(context, _kind),
              value: store.methodName(_method),
              onTap: _pickMethod,
            ),
          ],
        ),
        if (_old != null) ...[
          const SizedBox(height: 16),
          DeleteButton(label: context.t('Hapus', 'Delete'), onPressed: _delete),
        ],
      ],
    );
  }
}
