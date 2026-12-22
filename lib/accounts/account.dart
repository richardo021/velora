import 'package:sqlite3/sqlite3.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../core/words.dart';
import '../transactions/transaction.dart';

/// Tabungan adalah akun juga, yang punya target. Menabung berarti memindahkan
/// uang ke sana.
enum AccountKind { cash, bank, wallet, saving }

/// Sebab sebuah akun belum bisa dihapus.
enum AccountProblem { hasMoney, usedByRecurring, lastOne }

class Account {
  const Account({
    this.id,
    this.name = '',
    this.kind = AccountKind.cash,
    this.target,
    this.due,
    this.balance = 0,
  });

  Account._(Row row)
    : id = row['id'] as int,
      name = row['name'] as String,
      kind = AccountKind.values.byName(row['kind'] as String),
      target = row['target'] as int?,
      due = DateTime.tryParse(row['due'] as String? ?? ''),
      balance = row['balance'] as int;

  final int? id;
  final String name;
  final AccountKind kind;

  /// Hanya untuk tabungan: jumlah yang ingin dicapai, dan kapan.
  final int? target;
  final DateTime? due;

  /// Dihitung dari transaksi, dan tidak pernah minus (lihat [Store.write]).
  /// Untuk mengubahnya, lihat [Accounts.saveAccount].
  final int balance;

  Account copyWith({String? name, AccountKind? kind}) => Account(
    id: id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    target: target,
    due: due,
    balance: balance,
  );
}

extension Accounts on Store {
  /// [where] adalah syarat tambahan dalam SQL.
  List<Account> _accounts(String where) => [
    for (final row in db.select('''
      SELECT *, opening
        + (SELECT ifnull(sum(amount), 0) FROM transactions WHERE to_id = a.id)
        - (SELECT ifnull(sum(amount), 0) FROM transactions WHERE from_id = a.id)
        AS balance
      FROM accounts a WHERE $where ORDER BY id'''))
      Account._(row),
  ];

  // Akun yang dihapus muncul lagi bila transaksi lamanya diubah sehingga ada
  // uang di sana. Kalau tidak, uang itu hilang dari hitungan.
  static const _visible = '(hidden = 0 OR balance > 0)';

  /// Dalam urutan dari [arrangeAccounts]. Yang baru ada di paling bawah.
  List<Account> get accounts {
    final order = (setting('accountOrder') ?? '').split(',');
    int place(Account account) {
      final at = order.indexOf('${account.id}');
      return at < 0 ? order.length + account.id! : at;
    }

    return _accounts("kind <> 'saving' AND $_visible")
      ..sort((a, b) => place(a).compareTo(place(b)));
  }

  /// Memindahkan akun ke-[from] menjadi yang ke-[to].
  void arrangeAccounts(int from, int to) {
    final ids = [for (final account in accounts) account.id!];
    ids.insert(to, ids.removeAt(from));
    set('accountOrder', ids.join(','));
  }

  List<Account> get goals => _accounts("kind = 'saving' AND $_visible");

  /// Termasuk yang sudah dihapus, karena riwayat masih menyebutnya.
  Map<int, Account> get allAccounts => {
    for (final account in _accounts('1')) account.id!: account,
  };

  Account account(int id) => _accounts('id = $id').single;

  int get totalBalance => accounts.fold(0, (sum, a) => sum + a.balance);

  /// Uang di akun [id] yang bisa dipakai. Transaksi [except], misalnya yang
  /// sedang diubah, dianggap belum ada.
  int moneyIn(int id, {int? except}) =>
      db
              .select(
                '''
      SELECT opening
        + (SELECT ifnull(sum(amount), 0) FROM transactions
            WHERE to_id = a.id AND id IS NOT ?2)
        - (SELECT ifnull(sum(amount), 0) FROM transactions
            WHERE from_id = a.id AND id IS NOT ?2)
        AS money
      FROM accounts a WHERE id = ?1''',
                [id, except],
              )
              .single['money']
          as int;

  String accountName(Account account) =>
      account.name.isEmpty ? t('Uang Tunai', 'Cash') : account.name;

  /// [balance] menyamakan saldo dengan uang yang sebenarnya ada, tanpa
  /// menambah transaksi. Mengembalikan id akun.
  int saveAccount(Account account, {int? balance}) => write(() {
    final values = [
      account.name,
      account.kind.name,
      account.target,
      if (account.due case final due?) dayKey(due) else null,
    ];
    final id = account.id;
    if (id == null) {
      db.execute(
        'INSERT INTO accounts(name, kind, target, due, opening) '
        'VALUES (?, ?, ?, ?, ?)',
        [...values, balance ?? 0],
      );
      return db.lastInsertRowId;
    }
    final now = this.account(id);
    final change = balance == null ? 0 : balance - now.balance;
    db.execute(
      'UPDATE accounts SET name = ?, kind = ?, target = ?, due = ?, '
      'opening = opening + ? WHERE id = ?',
      [...values, change, id],
    );
    return id;
  });

  /// Apakah [deleteAccount] membutuhkan akun pengganti.
  bool needsNewHome(int id) => account(id).balance != 0 || _hasRecurring(id);

  bool _hasRecurring(int id) => db.select(
    'SELECT 1 FROM recurring WHERE account_id = ? LIMIT 1',
    [id],
  ).isNotEmpty;

  /// Uang dan transaksi rutinnya pindah ke [moveTo] lebih dulu, bila ada.
  /// Mengembalikan null bila berhasil.
  AccountProblem? deleteAccount(int id, {int? moveTo}) => write(() {
    if (moveTo != null) _empty(id, moveTo);
    return _deleteEmpty(id);
  });

  void _empty(int id, int moveTo) {
    final balance = account(id).balance;
    if (balance != 0) {
      saveTransaction(
        Transaction(
          kind: Kind.transfer,
          amount: balance,
          date: today,
          fromId: id,
          toId: moveTo,
        ),
      );
    }
    final kind = account(moveTo).kind;
    for (final (income, use) in [(0, Kind.expense), (1, Kind.income)]) {
      db.execute(
        'UPDATE recurring SET account_id = ?, method = ? '
        'WHERE account_id = ? AND income = ?',
        [moveTo, Method.usualFor(kind, use).name, id, income],
      );
    }
  }

  AccountProblem? _deleteEmpty(int id) {
    final account = this.account(id);
    if (account.balance != 0) return AccountProblem.hasMoney;
    if (account.kind != AccountKind.saving && accounts.length == 1) {
      return AccountProblem.lastOne;
    }
    if (_hasRecurring(id)) return AccountProblem.usedByRecurring;
    write(() {
      final used = db.select(
        'SELECT 1 FROM transactions WHERE ?1 IN (from_id, to_id) LIMIT 1',
        [id],
      ).isNotEmpty;
      db.execute(
        used
            ? 'UPDATE accounts SET hidden = 1 WHERE id = ?'
            : 'DELETE FROM accounts WHERE id = ?',
        [id],
      );
    });
    return null;
  }
}
