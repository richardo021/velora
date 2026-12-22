import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import '../core/schema.dart';
import '../core/store.dart';
import 'lock.dart';

enum BackupProblem { notBackup, newer }

/// Urutannya penting: yang disebut tabel lain lebih dulu.
const _tables = [
  'accounts',
  'categories',
  'debts',
  'recurring',
  'transactions',
  'items',
  'budgets',
];

final _keepSettings = "key IN ('${lockSettings.join("', '")}')";

extension Backup on Store {
  /// Seluruh catatan dalam satu berkas SQLite, tanpa kunci aplikasi.
  Uint8List backup() => _withTempFile((file) {
    db.execute('VACUUM INTO ?', [file.path]);
    final copy = sqlite3.open(file.path);
    try {
      copy
        // PIN benar-benar ditimpa, bukan hanya ditandai sudah dihapus.
        ..execute('PRAGMA secure_delete = ON')
        ..execute('DELETE FROM settings WHERE $_keepSettings');
    } finally {
      copy.close();
    }
    return file.readAsBytesSync();
  });

  /// Mengganti semua catatan dengan isi berkas cadangan. Bila berkasnya salah,
  /// catatan sekarang tidak berubah. Mengembalikan null bila berhasil.
  BackupProblem? restore(Uint8List bytes) => _withTempFile((file) {
    file.writeAsBytesSync(bytes, flush: true);
    try {
      final version = _checkedVersion(file);
      if (version > schemaVersion) return BackupProblem.newer;
      if (version < schemaVersion) _upgrade(file);
      _replaceWith(file);
      return null;
    } on SqliteException catch (problem) {
      if (problem.isPhoneTrouble) rethrow;
      return BackupProblem.notBackup;
    }
  });

  void _replaceWith(File file) {
    db.execute('ATTACH ? AS backup', [file.path]);
    try {
      write(() {
        for (final table in _tables.reversed) {
          db.execute('DELETE FROM main.$table');
        }
        for (final table in _tables) {
          db.execute('INSERT INTO main.$table SELECT * FROM backup.$table');
        }
        db
          ..execute('DELETE FROM main.settings WHERE NOT $_keepSettings')
          ..execute(
            'INSERT INTO main.settings SELECT * FROM backup.settings '
            'WHERE NOT $_keepSettings',
          );
      });
    } finally {
      db.execute('DETACH backup');
    }
  }

  void _upgrade(File file) {
    final copy = sqlite3.open(file.path);
    try {
      upgradeTables(copy);
    } finally {
      copy.close();
    }
  }

  /// Melempar [SqliteException] bila berkasnya bukan cadangan yang utuh.
  int _checkedVersion(File file) {
    final copy = sqlite3.open(file.path, mode: OpenMode.readOnly);
    try {
      final check = copy.select('PRAGMA integrity_check(1)').single;
      if (check.columnAt(0) != 'ok' || copy.userVersion == 0) {
        throw SqliteException(
          extendedResultCode: SqlError.SQLITE_CORRUPT,
          message: '${check.columnAt(0)}',
        );
      }
      return copy.userVersion;
    } finally {
      copy.close();
    }
  }
}

T _withTempFile<T>(T Function(File file) use) {
  final folder = Directory.systemTemp.createTempSync('finscan-cadangan');
  try {
    return use(File('${folder.path}/cadangan.db'));
  } finally {
    folder.deleteSync(recursive: true);
  }
}
