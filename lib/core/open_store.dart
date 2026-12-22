import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import '../scan/receipt.dart';
import '../transactions/category.dart';
import '../transactions/transaction.dart';
import 'schema.dart';
import 'store.dart';

/// Membuka catatan di [folder]. Berkas yang rusak disisihkan, bukan ditimpa,
/// supaya isinya masih bisa diselamatkan. Melempar [SqliteException] bila
/// penyimpanan HP yang bermasalah, misalnya penuh.
Store openStore(String folder) {
  // Nama lama aplikasi ini. Jangan diganti, karena catatan yang sudah ada
  // tersimpan di berkas ini.
  final file = File('$folder/finscan.db');
  final oldNotes = File('$folder/catatan.json');
  Store store;
  try {
    store = _open(file);
  } on SqliteException catch (problem) {
    if (problem.isPhoneTrouble) rethrow;
    _setAside(file);
    store = _open(file, damaged: true);
  }
  if (!oldNotes.existsSync()) return store;
  try {
    store.write(() => _importOldNotes(store, oldNotes.readAsStringSync()));
    oldNotes.renameSync('${oldNotes.path}.dipindahkan');
    return store;
  } on SqliteException {
    // Penyimpanan HP penuh. Dicoba lagi saat aplikasi dibuka berikutnya.
    return store;
  } on Object {
    _setAside(oldNotes);
    store.db.close();
    return _open(file, damaged: true);
  }
}

Store _open(File file, {bool damaged = false}) {
  final db = sqlite3.open(file.path);
  try {
    final check = db.select('PRAGMA quick_check(1)').single.columnAt(0);
    if (check != 'ok' || db.userVersion > schemaVersion) {
      throw SqliteException(
        extendedResultCode: SqlError.SQLITE_CORRUPT,
        message: '$check, versi ${db.userVersion}',
      );
    }
    return Store(db, damaged: damaged);
  } catch (_) {
    db.close();
    rethrow;
  }
}

void _setAside(File file) {
  final now = DateTime.now().millisecondsSinceEpoch;
  file.renameSync('${file.path}.rusak-$now');
  // Sisa penulisan yang terputus adalah milik berkas tadi.
  final journal = File('${file.path}-journal');
  if (journal.existsSync()) {
    journal.renameSync('${file.path}.rusak-$now-journal');
  }
}

/// Catatan belanja dari versi pertama aplikasi, yang disimpan sebagai JSON.
void _importOldNotes(Store store, String text) {
  final json = jsonDecode(text) as Map<String, dynamic>;
  final shopping = store.categories().firstWhere((c) => c.icon == 'shopping');
  final (:accountId, :method) = store.lastUsed(Kind.expense);
  var total = 0;
  for (final item in json['receipts'] as List) {
    final old = item as Map<String, dynamic>;
    final receipt = Receipt.fromJson(old);
    // Belanja tanpa harga tidak bisa dihitung.
    if (receipt.total <= 0) continue;
    total += receipt.total;
    store.saveTransaction(
      Transaction(
        kind: Kind.expense,
        amount: receipt.total,
        date: receipt.date,
        fromId: accountId,
        categoryId: shopping.id,
        method: method,
        note: receipt.store,
        discount: receipt.discount,
        tax: receipt.tax,
      ),
      items: receipt.items,
    );
  }
  // Uangnya sudah keluar sebelum saldo dicatat di sini.
  store.db.execute('UPDATE accounts SET opening = opening + ? WHERE id = ?', [
    total,
    accountId,
  ]);
  store.set('textSize', json['textSize'] as String?);
}
