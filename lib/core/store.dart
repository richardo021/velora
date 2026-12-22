import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import 'dates.dart';
import 'schema.dart';

extension PhoneTrouble on SqliteException {
  /// Sebabnya ada di HP, misalnya penyimpanannya penuh, bukan di isi berkasnya.
  bool get isPhoneTrouble => const {
    SqlError.SQLITE_BUSY,
    SqlError.SQLITE_LOCKED,
    SqlError.SQLITE_NOMEM,
    SqlError.SQLITE_READONLY,
    SqlError.SQLITE_IOERR,
    SqlError.SQLITE_FULL,
    SqlError.SQLITE_CANTOPEN,
  }.contains(resultCode);
}

/// Semua catatan dan pengaturan, tersimpan di satu berkas SQLite di HP ini.
/// Tiap fitur menambahkan bagiannya sendiri lewat extension di foldernya.
class Store extends ChangeNotifier {
  Store(this.db, {this.now = DateTime.now, this.damaged = false}) {
    final version = db.userVersion;
    // Sebelum foreign key dinyalakan. Lihat [upgradeTables].
    if (version > 0 && version < schemaVersion) write(() => upgradeTables(db));
    db.execute('PRAGMA foreign_keys = ON');
    if (version == 0) {
      write(() => createTables(db));
    } else {
      // Catatan dari versi sebelumnya bisa masih minus.
      _noMinus();
      _loadSettings();
    }
  }

  final Database db;
  final DateTime Function() now;

  /// Catatan lama tidak bisa dibuka, jadi aplikasi mulai dari kosong.
  final bool damaged;

  DateTime get today => dayOf(now());

  /// Memperbarui tampilan, misalnya karena hari sudah berganti.
  void refresh() => notifyListeners();

  late Map<String, String> _settings;

  String? setting(String key) => _settings[key];

  void set(String key, String? value) => write(
    () => value == null
        ? db.execute('DELETE FROM settings WHERE key = ?', [key])
        : db.execute('REPLACE INTO settings VALUES (?, ?)', [key, value]),
  );

  void _loadSettings() => _settings = {
    for (final row in db.select('SELECT * FROM settings'))
      row['key'] as String: row['value'] as String,
  };

  /// Menjalankan [change] sepenuhnya atau tidak sama sekali. Melempar
  /// [SqliteException] bila gagal, misalnya karena penyimpanan HP penuh.
  T write<T>(T Function() change) {
    // Bagian dari perubahan yang lebih besar, jadi ikut disimpan bersamanya.
    if (!db.autocommit) return change();
    db.execute('BEGIN IMMEDIATE');
    final T result;
    try {
      result = change();
      _noMinus();
      db.execute('COMMIT');
    } catch (_) {
      // Saat penyimpanan penuh, SQLite kadang sudah membatalkannya sendiri.
      if (!db.autocommit) db.execute('ROLLBACK');
      rethrow;
    }
    _loadSettings();
    notifyListeners();
    return result;
  }

  /// Saldo tidak pernah minus. Uang yang keluar lebih banyak dari yang pernah
  /// tercatat berarti saldo awalnya kurang, jadi saldo awalnya ditambah sampai
  /// saldonya nol. Kalau tidak, uang yang masuk sesudahnya hanya menutup
  /// kekurangan itu dan tidak terlihat di saldo.
  void _noMinus() => db.execute('''
    UPDATE accounts SET opening =
        (SELECT ifnull(sum(amount), 0) FROM transactions
          WHERE from_id = accounts.id)
      - (SELECT ifnull(sum(amount), 0) FROM transactions
          WHERE to_id = accounts.id)
    WHERE opening
      + (SELECT ifnull(sum(amount), 0) FROM transactions
          WHERE to_id = accounts.id)
      < (SELECT ifnull(sum(amount), 0) FROM transactions
          WHERE from_id = accounts.id)''');
}
