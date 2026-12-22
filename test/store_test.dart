import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/open_store.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/core/words.dart';
import 'package:money_app/transactions/transaction.dart';
import 'package:sqlite3/sqlite3.dart';

import 'helpers.dart';

void main() {
  group('berkas di HP', () {
    late Directory dir;
    late Store store;
    setUp(() => dir = Directory.systemTemp.createTempSync('finscan'));
    tearDown(() {
      store.db.close();
      dir.deleteSync(recursive: true);
    });

    test('catatan tetap ada setelah aplikasi dibuka lagi', () {
      store = openStore(dir.path)..spend(5000, note: 'Roti');
      store.db.close();
      store = openStore(dir.path);
      expect(store.recentTransactions(5).single.note, 'Roti');
      expect(store.accounts, hasLength(1), reason: 'bawaan tidak dobel');
    });

    test('catatan dari versi 1 tetap utuh dan bisa dipakai', () {
      store = openStore(dir.path)..spend(5000, note: 'Roti');
      toVersion1(store.db);
      store.db.close();
      store = openStore(dir.path);
      expect(store.damaged, isFalse);
      expect(store.recentTransactions(5).single.note, 'Roti');
      store.saveAccount(const Account(name: 'BRI', kind: AccountKind.bank));
      store.db.close();
      store = openStore(dir.path);
      expect(store.accounts.last.name, 'BRI');
    });

    test(
      'naik versi tidak menghapus barang struk, dan utang bisa direlakan',
      () {
        store = openStore(dir.path);
        store.saveTransaction(
          Transaction(
            kind: Kind.expense,
            amount: 9300,
            date: today,
            fromId: store.cash,
            categoryId: store.categoryId('food'),
            note: 'Indomaret',
          ),
          items: const [ReceiptItem(name: 'Indomie', qty: 3, price: 3100)],
        );
        final id = store.saveDebt(
          Debt(
            person: 'Budi',
            amount: 50000,
            date: today,
            accountId: store.cash,
          ),
        );
        toVersion1(store.db);
        store.db.close();
        store = openStore(dir.path);
        expect(store.damaged, isFalse);
        final receipt = store.recentTransactions(5).last;
        expect(store.items(receipt.id!).single.name, 'Indomie');
        store.writeOffDebt(id);
        expect(store.debt(id).settled, isTrue);
        expect(store.db.select('PRAGMA foreign_key_check'), isEmpty);
      },
    );

    test('penyimpanan HP yang bermasalah bukan berarti catatannya rusak', () {
      store = openStore(dir.path)..spend(5000, note: 'Roti');
      toVersion1(store.db);
      store.db.close();
      // Di sini SQLite tidak bisa membuat berkas sementaranya.
      final blocker = Directory('${dir.path}/finscan.db-journal')..createSync();
      expect(() => openStore(dir.path), throwsA(isA<SqliteException>()));
      blocker.deleteSync();
      store = openStore(dir.path);
      expect(store.damaged, isFalse);
      expect(store.recentTransactions(5).single.note, 'Roti');
    });

    test('berkas rusak disimpan terpisah dan diberitahukan', () {
      File('${dir.path}/finscan.db').writeAsStringSync('bukan database ' * 99);
      store = openStore(dir.path);
      expect(store.damaged, isTrue);
      store.spend(5000);
      expect(
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.contains('rusak'))
            .single
            .readAsStringSync(),
        startsWith('bukan database'),
      );
      store.db.close();
      store = openStore(dir.path);
      expect(store.damaged, isFalse);
      expect(store.recentTransactions(5), hasLength(1));
    });

    group('catatan dari versi sebelumnya', () {
      late File old;
      setUp(() => old = File('${dir.path}/catatan.json'));

      test('dipindahkan lengkap, hanya sekali', () {
        old.writeAsStringSync(
          jsonEncode({
            'textSize': 'large',
            'receipts': [
              {
                'id': 1,
                'store': 'Indomaret',
                'date': '2026-12-18T00:00:00.000',
                'items': [
                  {'name': 'Indomie', 'qty': 3.0, 'price': 3100},
                  {'name': 'Aqua', 'qty': 2, 'price': 3500},
                ],
                'discount': 300,
                'tax': 0,
                'total': 16000,
              },
            ],
          }),
        );
        store = openStore(dir.path);
        final moved = store.recentTransactions(5).single;
        expect(moved.kind, Kind.expense);
        expect(moved.amount, 16000);
        expect(moved.note, 'Indomaret');
        expect(moved.date, DateTime(2026, 12, 18));
        expect(moved.discount, 300);
        expect(store.items(moved.id!).map((i) => i.name), ['Indomie', 'Aqua']);
        expect(store.textSize, TextSize.large);
        // Uang itu sudah keluar sebelum saldo dicatat, jadi saldo mulai dari 0.
        expect(store.accounts.single.balance, 0);

        store.db.close();
        store = openStore(dir.path);
        expect(store.recentTransactions(5), hasLength(1));
      });

      test('yang rusak disimpan terpisah dan diberitahukan', () {
        old.writeAsStringSync('{"receipts": [{"id": 1, "sto');
        store = openStore(dir.path);
        expect(store.damaged, isTrue);
        expect(store.recentTransactions(5), isEmpty);
        expect(
          dir.listSync().whereType<File>().where(
            (f) => f.path.contains('catatan.json.rusak'),
          ),
          hasLength(1),
        );
      });
    });
  });

  test('kode galat SQLite yang sebabnya ada di HP dikenali', () {
    bool isPhoneTrouble(int code) =>
        SqliteException(extendedResultCode: code, message: '').isPhoneTrouble;
    // Penuh, gagal menulis, hanya bisa dibaca, sedang dipakai, kurang memori,
    // dan tidak bisa dibuka. Beberapa di antaranya kode yang lebih rinci.
    for (final code in [13, 10, 778, 8, 1032, 5, 6, 7, 14, 526]) {
      expect(isPhoneTrouble(code), isTrue, reason: '$code');
    }
    // Berkasnya rusak, bukan catatan, atau isinya tidak cocok.
    for (final code in [11, 267, 26, 1, 19]) {
      expect(isPhoneTrouble(code), isFalse, reason: '$code');
    }
  });

  test('gagal di tengah jalan tidak mengubah apa pun', () {
    final store = newStore()..spend(5000);
    var changes = 0;
    store.addListener(() => changes++);
    expect(
      () => store.write(() {
        store.db.execute('DELETE FROM transactions');
        store.db.execute('INSERT INTO tidak_ada VALUES (1)');
      }),
      throwsA(isA<SqliteException>()),
    );
    expect(store.recentTransactions(5), hasLength(1));
    expect(changes, 0);
    store.spend(1000);
    expect(changes, 1);
  });

  test('pengaturan diingat dan bisa dikosongkan', () {
    final store = newStore();
    expect(store.textSize, TextSize.normal);
    store.set('textSize', TextSize.extraLarge.name);
    expect(store.textSize, TextSize.extraLarge);
    store.set('textSize', null);
    expect(store.textSize, TextSize.normal);
  });

  test('tanggal ditulis dengan kata yang akrab, dalam dua bahasa', () {
    final store = newStore();
    List<String> labels() => [
      store.dayLabel(DateTime(2026, 12, 20)),
      store.dayLabel(DateTime(2026, 12, 19)),
      store.dayLabel(DateTime(2026, 12, 21)),
      store.dayLabel(DateTime(2026, 8, 17)),
      store.dayLabel(DateTime(2025, 12, 18)),
      store.fullDate(DateTime(2026, 5, 1)),
      store.monthYear(DateTime(2026, 5, 1)),
      store.longDay(DateTime(2026, 5, 1)),
    ];
    expect(labels(), [
      'Hari ini',
      'Kemarin',
      'Besok',
      '17 Agu',
      '18 Des 2025',
      '1 Mei 2026',
      'Mei 2026',
      'Jumat, 1 Mei',
    ]);
    store.set('language', Language.en.name);
    expect(labels(), [
      'Today',
      'Yesterday',
      'Tomorrow',
      '17 Aug',
      '18 Dec 2025',
      '1 May 2026',
      'May 2026',
      'Friday, 1 May',
    ]);
  });
}
