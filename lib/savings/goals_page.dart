import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/money.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/transaction.dart';
import '../transactions/transaction_page.dart';
import 'goal.dart';

/// Keadaan sebuah tabungan dalam kata dan gambar.
class GoalView extends StatelessWidget {
  const GoalView(this.goal, {super.key});

  final Account goal;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final muted = text.bodyLarge?.copyWith(
      color: ColorScheme.of(context).onSurfaceVariant,
    );
    final needed = goal.neededPerMonth(store.today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Sides(
          left: Text(goal.name, style: text.titleMedium),
          right: Text(
            '${(goal.progress * 100).floor()}%',
            style: text.titleMedium,
          ),
        ),
        Meter(goal.progress),
        const SizedBox(height: 2),
        MoneyText(
          context.t(
            'Terkumpul ${rupiah(goal.balance)} dari ${rupiah(goal.target!)}',
            '${rupiah(goal.balance)} of ${rupiah(goal.target!)} saved',
          ),
          style: muted,
        ),
        if (goal.reached)
          Text(
            context.t('Target tercapai. Selamat!', 'Goal reached. Well done!'),
            style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          )
        else if (needed != null)
          MoneyText(
            context.t(
              'Sisihkan ${rupiah(needed)} per bulan supaya tercapai '
                  '${store.monthYear(goal.due!)}',
              'Set aside ${rupiah(needed)} a month to get there by '
                  '${store.monthYear(goal.due!)}',
            ),
            style: muted,
          )
        else if (goal.due != null)
          MoneyText(
            context.t(
              'Tanggalnya sudah lewat. Masih kurang ${rupiah(goal.left)}.',
              'The date has passed. Still ${rupiah(goal.left)} to go.',
            ),
            style: muted,
          ),
      ],
    );
  }
}

/// Uang yang disisihkan untuk sebuah tujuan.
class GoalsPage extends StatelessWidget {
  const GoalsPage({super.key});

  /// Menabung dan mengambilnya adalah perpindahan uang antar-akun.
  void _move(BuildContext context, {int? from, int? to}) {
    final store = context.store;
    final account = store.lastUsed(Kind.expense).accountId;
    push<void>(
      context,
      TransactionPage(
        transaction: Transaction(
          kind: Kind.transfer,
          amount: 0,
          date: store.today,
          fromId: from ?? account,
          toId: to ?? account,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goals = context.store.goals;
    return SubPage(
      title: context.t('Tabungan', 'Savings'),
      bottom: FilledButton.icon(
        onPressed: () => push<void>(context, const GoalForm()),
        icon: const Icon(Icons.add),
        label: Text(context.t('Tambah target', 'Add goal')),
      ),
      children: [
        if (goals.isEmpty)
          EmptyNote(
            icon: Icons.savings_outlined,
            title: context.t('Belum ada tabungan', 'No savings yet'),
            body: context.t(
              'Buat target untuk hal yang Anda inginkan, misalnya laptop, '
                  'liburan, atau dana darurat.',
              'Set a goal for something you want, such as a laptop, a '
                  'holiday, or an emergency fund.',
            ),
          ),
        for (final goal in goals)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TapRow(
                    onTap: () => push<void>(context, GoalForm(goal: goal)),
                    child: GoalView(goal),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      cardSide(context),
                      0,
                      cardSide(context),
                      cardSide(context),
                    ),
                    child: LayoutBuilder(
                      builder: (context, room) => TwoButtons(
                        small: true,
                        room: room.maxWidth,
                        other: goal.balance > 0
                            ? (
                                context.t('Ambil uang', 'Take money'),
                                () => _move(context, from: goal.id),
                              )
                            : null,
                        main: (
                          context.t('Menabung', 'Save money'),
                          () => _move(context, to: goal.id),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Membuat atau mengubah target tabungan.
class GoalForm extends StatefulWidget {
  const GoalForm({super.key, this.goal});

  final Account? goal;

  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> {
  late final _old = widget.goal;
  late final _name = TextEditingController(text: _old?.name);
  late final _target = TextEditingController(
    text: moneyInput(_old?.target ?? 0),
  );
  final _saved = TextEditingController();
  late DateTime? _due = _old?.due;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _saved.dispose();
    super.dispose();
  }

  String _save() {
    final name = _name.text.trim();
    context.store.saveAccount(
      Account(
        id: _old?.id,
        name: name,
        kind: AccountKind.saving,
        target: parseMoney(_target.text),
        due: _due,
      ),
      balance: _old == null ? parseMoney(_saved.text) : null,
    );
    return context.t('Target $name tersimpan', 'Goal $name saved');
  }

  Future<void> _pickDue() async {
    final today = context.store.today;
    final date = await pickDate(
      context,
      title: context.t('Ingin tercapai', 'Reach it by'),
      initial: _due ?? today,
      last: farAhead(today),
    );
    if (date != null) setState(() => _due = date);
  }

  void _delete() {
    final store = context.store;
    askToDelete(
      context,
      title: context.t('Hapus target ini?', 'Delete this goal?'),
      body: context.t(
        'Riwayat menabungnya tetap ada.',
        'Its past records stay.',
      ),
      news: context.t('Target sudah dihapus', 'Goal deleted'),
      delete: () => store.deleteAccount(_old!.id!) == null
          ? null
          : context.t(
              'Masih ada uang di tabungan ini. Tekan Ambil uang dulu untuk '
                  'memindahkannya.',
              'There is still money in this goal. Tap Take money first to '
                  'move it.',
            ),
    );
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: _old == null
        ? context.t('Target baru', 'New goal')
        : context.t('Ubah target', 'Edit goal'),
    values: () => (_name.text, _target.text, _saved.text, _due),
    onSave: _save,
    children: [
      const SizedBox(height: 8),
      InputField(
        label: context.t('Menabung untuk apa?', 'What is it for?'),
        controller: _name,
        autofocus: _old == null,
        last: false,
        check: (text) => text.isEmpty
            ? context.t(
                'Isi tujuannya, misalnya Laptop',
                'Enter your goal, for example Laptop',
              )
            : null,
      ),
      const SizedBox(height: 28),
      InputField(
        label: context.t('Uang yang dibutuhkan', 'Money needed'),
        controller: _target,
        kind: FieldKind.money,
        last: _old != null,
        check: (text) => parseMoney(text) > 0
            ? null
            : context.t(
                'Isi jumlahnya, misalnya 5.000.000',
                'Enter the amount, for example 5.000.000',
              ),
      ),
      if (_old == null) ...[
        const SizedBox(height: 28),
        InputField(
          label: context.t('Sudah terkumpul', 'Already saved'),
          controller: _saved,
          kind: FieldKind.money,
        ),
      ],
      const SizedBox(height: 24),
      CardList(
        children: [
          PickRow(
            label: context.t('Ingin tercapai', 'Reach it by'),
            value: _due == null
                ? context.t('Kapan saja', 'Any time')
                : context.store.dayLabel(_due!),
            onTap: _pickDue,
          ),
        ],
      ),
      if (_due != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _due = null),
            child: Text(context.t('Hapus tanggalnya', 'Remove the date')),
          ),
        ),
      if (_old != null) ...[
        const SizedBox(height: 16),
        DeleteButton(
          label: context.t('Hapus target', 'Delete goal'),
          onPressed: _delete,
        ),
      ],
    ],
  );
}
