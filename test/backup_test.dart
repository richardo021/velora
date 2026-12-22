import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/recurring/recurring.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/settings/backup.dart';
import 'package:money_app/settings/lock.dart';
import 'package:money_app/transactions/transaction.dart';
import 'package:sqlite3/sqlite3.dart';

import 'helpers.dart';

Store _fullStore() {
  final store = newStore();
  store
    ..saveAccount(
      const Account(name: 'Laptop', kind: AccountKind.saving, target: 5000),
      balance: 700,
    )
    ..saveTransaction(
      Transaction(
        kind: Kind.expense,
        amount: 9300,
        date: today,
        fromId: store.bank,
        categoryId: store.categoryId('food'),
        note: 'Indomaret',
      ),
      items: const [ReceiptItem(name: 'Indomie', qty: 3, price: 3100)],
    )
    ..saveBudget(const Budget(period: Period.month, amount: 100000))
    ..saveRecurring(
      Recurring(
        name: 'Listrik',
        amount: 5,
        accountId: store.cash,
        categoryId: store.categoryId('bills'),
        every: Period.month,
        start: today,
      ),
    )
    ..payDebt(
      store.saveDebt(
        Debt(person: 'Budi', amount: 50, date: today, accountId: store.cash),
      ),
      amount: 20,
      date: today,
      accountId: store.cash,
    )
    ..set('textSize', TextSize.large.name);
  return store;
}

/// Folder sementara yang isinya sudah disiapkan.
class _Prepared extends Fake implements Directory {
  _Prepared(this.folder);

  final Directory folder;

  @override
  Directory createTempSync([String? prefix]) => folder;
}

/// Seluruh isi database sebagai teks, untuk membandingkan dua penyimpanan.
String _contents(Store store) => [
  for (final table in [
    'accounts',
    'categories',
    'debts',
    'recurring',
    'transactions',
    'items',
    'budgets',
  ])
    '$table ${store.db.select('SELECT * FROM $table').rows}',
].join('\n');

void main() {
  test('dipulihkan di HP baru persis seperti semula', () {
    final before = _fullStore();
    final phone = newStore()..spend(123, note: 'Akan diganti');
    var changes = 0;
    phone.addListener(() => changes++);
    expect(phone.restore(before.backup()), isNull);
    expect(_contents(phone), _contents(before));
    expect(phone.textSize, TextSize.large);
    expect(changes, 1);
    // Tetap bisa dipakai setelah dipulihkan.
    phone.spend(1);
    expect(phone.recentTransactions(9), hasLength(4));
  });

  test('cadangan dari versi sebelumnya tetap bisa dipulihkan', () {
    final before = _fullStore();
    final contents = _contents(before);
    toVersion1(before.db);
    final phone = newStore();
    expect(phone.restore(before.backup()), isNull);
    expect(_contents(phone), contents);
  });

  test('penyimpanan HP yang bermasalah bukan berarti cadangannya salah', () {
    final before = _fullStore();
    toVersion1(before.db);
    final backup = before.backup();
    // Di sini SQLite tidak bisa membuat berkas sementaranya.
    final folder = Directory.systemTemp.createTempSync();
    Directory('${folder.path}/cadangan.db-journal').createSync();
    IOOverrides.runZoned(
      () => expect(
        () => newStore().restore(backup),
        throwsA(isA<SqliteException>()),
      ),
      getSystemTempDirectory: () => _Prepared(folder),
    );
    expect(folder.existsSync(), isFalse, reason: 'tidak meninggalkan sisa');
  });

  test('PIN tidak ikut di berkas cadangan, dan PIN HP ini tetap berlaku', () {
    final old = _fullStore()..setPin('111111');
    final backup = old.backup();
    expect(latin1.decode(backup), isNot(contains(old.setting('pin'))));
    expect(old.tryPin('111111'), isTrue, reason: 'aplikasi ini tidak berubah');

    final phone = newStore()..setPin('222222');
    expect(phone.restore(backup), isNull);
    expect(phone.tryPin('222222'), isTrue);
  });

  group('berkas yang salah ditolak tanpa menyentuh catatan sekarang', () {
    late Store store;
    late String before;
    setUp(() {
      store = _fullStore();
      before = _contents(store);
    });
    void expectRefused(Uint8List bytes, BackupProblem problem) {
      expect(store.restore(bytes), problem);
      expect(_contents(store), before);
      store.spend(1);
    }

    test('bukan berkas cadangan', () {
      expect(store.restore(Uint8List(0)), BackupProblem.notBackup);
      expectRefused(
        utf8.encode('Ini daftar belanja saya. ' * 99),
        BackupProblem.notBackup,
      );
    });

    test('database milik aplikasi lain', () {
      final dir = Directory.systemTemp.createTempSync();
      sqlite3.open('${dir.path}/lain.db')
        ..execute('CREATE TABLE accounts(id)')
        ..execute('PRAGMA user_version = 1')
        ..close();
      final bytes = File('${dir.path}/lain.db').readAsBytesSync();
      dir.deleteSync(recursive: true);
      expectRefused(bytes, BackupProblem.notBackup);
    });

    test('terpotong', () {
      final backup = store.backup();
      expectRefused(
        Uint8List.sublistView(backup, 0, backup.length ~/ 2),
        BackupProblem.notBackup,
      );
    });

    test('rusak di tengah', () {
      final backup = store.backup();
      expectRefused(
        Uint8List.fromList(backup)..fillRange(4096, backup.length - 4096, 7),
        BackupProblem.notBackup,
      );
    });

    test('rusak satu huruf saja', () {
      final backup = store.backup();
      final dir = Directory.systemTemp.createTempSync();
      final file = File('${dir.path}/cadangan.db')..writeAsBytesSync(backup);
      final copy = sqlite3.open(file.path);
      final page =
          copy
                  .select(
                    'SELECT rootpage FROM sqlite_schema '
                    "WHERE name = 'transactions_date'",
                  )
                  .single['rootpage']
              as int;
      copy.close();
      dir.deleteSync(recursive: true);
      // Tanggal di daftar urutnya menjadi berbeda dengan yang di catatan.
      final date = latin1.decode(backup).indexOf('2026-', (page - 1) * 4096);
      expectRefused(
        Uint8List.fromList(backup)..[date + 3] = 0x37,
        BackupProblem.notBackup,
      );
    });

    test('dibuat oleh versi yang lebih baru', () {
      final newer = _fullStore()..db.userVersion = 99;
      expectRefused(newer.backup(), BackupProblem.newer);
    });

    test('isinya melanggar aturan catatan', () {
      final odd = _fullStore();
      odd.db
        ..execute('PRAGMA ignore_check_constraints = ON')
        ..execute('UPDATE transactions SET amount = -5');
      expectRefused(odd.backup(), BackupProblem.notBackup);
    });
  });

  test('tidak ada berkas sementara yang tertinggal', () {
    int files() => Directory.systemTemp
        .listSync()
        .where((f) => f.path.contains('finscan-cadangan'))
        .length;
    final before = files();
    final store = _fullStore();
    store
      ..restore(store.backup())
      ..restore(utf8.encode('salah'));
    expect(files(), before);
  });
}
