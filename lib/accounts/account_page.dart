import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/preferences.dart';
import '../core/widgets.dart';
import 'account.dart';
import 'account_card.dart';
import 'accounts_page.dart';
import 'brand.dart';

/// Membuat atau mengubah akun.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.account});

  final Account? account;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final _old = widget.account;
  late final _name = TextEditingController(
    text: _old == null ? '' : context.store.accountName(_old),
  );
  late final _balance = TextEditingController(
    text: moneyInput(_old?.balance ?? 0),
  );
  late var _kind = _old?.kind ?? AccountKind.bank;

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  /// Akun menurut isian sekarang.
  Account get _entered {
    final account = Account(
      id: _old?.id,
      name: _name.text.trim(),
      kind: _kind,
      balance: parseMoney(_balance.text),
    );
    // Nama yang dikenal sudah menentukan jenisnya.
    return account.copyWith(kind: Brand.of(account)?.kind);
  }

  /// Salah satu [Brand], atau [AccountKind] untuk yang lain.
  Object get _type => Brand.of(_entered) ?? _kind;

  void _useType(Object type) {
    final old = _type;
    if (type == old) return;
    setState(() {
      if (type is Brand) {
        _kind = type.kind;
        _name.text = type.title;
      } else {
        _kind = type as AccountKind;
        // Nama bank yang tadi dipilih tidak berlaku lagi.
        if (old is Brand) _name.clear();
      }
    });
  }

  String _save() {
    final store = context.store;
    final entered = _entered;
    final name = entered.name;
    store.saveAccount(
      // Nama bawaan yang tidak diubah tetap mengikuti bahasa aplikasi.
      _old != null && name == store.accountName(_old)
          ? entered.copyWith(name: _old.name)
          : entered,
      balance: entered.balance,
    );
    return context.t('Akun $name tersimpan', 'Account $name saved');
  }

  Future<void> _delete() async {
    final store = context.store;
    final id = _old!.id!;
    final name = store.accountName(_old);
    final balance = store.account(id).balance;
    final amount = store.shownBalance(balance);
    int? moveTo;
    if (store.needsNewHome(id)) {
      moveTo = await pickAccount(
        context,
        title: balance > 0
            ? context.t('Pindahkan $amount ke mana?', 'Move $amount to where?')
            : context.t(
                'Transaksi rutinnya pindah ke mana?',
                'Move its recurring payments to where?',
              ),
        value: null,
        except: id,
      );
      if (moveTo == null || !mounted) return;
    }
    final target = moveTo == null
        ? ''
        : store.accountName(store.account(moveTo));
    await askToDelete(
      context,
      title: context.t('Hapus akun $name?', 'Delete account $name?'),
      body: [
        if (balance > 0)
          context.t('$amount pindah ke $target.', '$amount moves to $target.')
        else if (moveTo != null)
          context.t(
            'Transaksi rutinnya pindah ke $target.',
            'Its recurring payments move to $target.',
          ),
        context.t('Riwayat transaksinya tetap ada.', 'Its past records stay.'),
      ].join(' '),
      news: context.t('Akun $name sudah dihapus', 'Account $name deleted'),
      delete: () => store.deleteAccount(id, moveTo: moveTo) == null
          ? null
          // Yang lain sudah diurus lewat akun penggantinya.
          : context.t(
              'Ini satu-satunya akun Anda, jadi tidak bisa dihapus.',
              'This is your only account, so it cannot be deleted.',
            ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_name, _balance]),
    builder: (context, _) => _form(context),
  );

  Widget _form(BuildContext context) {
    final entered = _entered;
    final type = _type;
    return FormPage(
      title: _old == null
          ? context.t('Akun baru', 'New account')
          : context.t('Ubah akun', 'Edit account'),
      values: () => (_kind, _name.text, _balance.text),
      onSave: _save,
      children: [
        // Semua isinya sudah ada di kolom isian.
        ExcludeSemantics(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                child: AccountCard(
                  key: ValueKey(type),
                  entered.name.isEmpty
                      ? entered.copyWith(
                          name: context.t('Akun baru', 'New account'),
                        )
                      : entered,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Choices<Object>(
          label: context.t('Jenis akun', 'Account type'),
          values: const [
            ...Brand.values,
            AccountKind.bank,
            AccountKind.wallet,
            AccountKind.cash,
          ],
          value: type,
          name: (type) => switch (type) {
            Brand() => type.title,
            AccountKind.bank => context.t('Bank lain', 'Other bank'),
            AccountKind.wallet => context.t(
              'Dompet digital lain',
              'Other e-wallet',
            ),
            _ => context.t('Tunai', 'Cash'),
          },
          icon: (type) =>
              accountIcon(type is Brand ? type.kind : type as AccountKind),
          onPick: _useType,
        ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Nama akun', 'Account name'),
          controller: _name,
          last: false,
          check: (text) => text.isEmpty
              ? context.t(
                  'Isi namanya, misalnya BCA',
                  'Enter a name, for example BCA',
                )
              : null,
        ),
        const SizedBox(height: 28),
        InputField(
          label: context.t('Saldo sekarang', 'Balance now'),
          controller: _balance,
          kind: FieldKind.money,
        ),
        if (_old != null) ...[
          const SizedBox(height: 16),
          DeleteButton(
            label: context.t('Hapus akun', 'Delete account'),
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}
