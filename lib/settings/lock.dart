import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import '../core/store.dart';

const pinLength = 6;

/// Pengaturan yang hanya berlaku di HP ini, jadi tidak ikut dicadangkan.
const lockSettings = ['pin', 'pinFails', 'pinFailedAt', 'biometrics'];

const _triesBeforeWaiting = 5;
const _wait = Duration(seconds: 30);

/// Kunci aplikasi dengan PIN.
extension Lock on Store {
  bool get hasPin => setting('pin') != null;

  bool get biometrics => setting('biometrics') != null;

  /// Null mematikan kunci.
  void setPin(String? pin) => write(() {
    for (final key in lockSettings) {
      set(key, null);
    }
    if (pin != null) {
      final random = Random.secure();
      final salt = base64.encode([
        for (var i = 0; i < 16; i++) random.nextInt(256),
      ]);
      set('pin', '$salt ${_hash(pin, salt)}');
    }
  });

  /// Lama menunggu sebelum boleh mencoba lagi setelah berkali-kali salah.
  Duration get pinWait {
    final fails = int.parse(setting('pinFails') ?? '0');
    if (fails < _triesBeforeWaiting) return Duration.zero;
    final failedAt = DateTime.fromMillisecondsSinceEpoch(
      int.parse(setting('pinFailedAt')!),
    );
    final left = failedAt.add(_wait).difference(now());
    if (left.isNegative) return Duration.zero;
    return left > _wait ? _wait : left;
  }

  bool tryPin(String pin) {
    if (pinWait > Duration.zero) return false;
    final [salt, hash] = setting('pin')!.split(' ');
    final right = _hash(pin, salt) == hash;
    final fails = int.parse(setting('pinFails') ?? '0');
    if (right && fails == 0) return true;
    try {
      write(() {
        set('pinFails', right ? null : '${fails + 1}');
        set('pinFailedAt', right ? null : '${now().millisecondsSinceEpoch}');
      });
    } on SqliteException {
      // Penyimpanan yang penuh tidak boleh mengunci pemiliknya di luar.
    }
    return right;
  }
}

/// PBKDF2 sepanjang satu blok. Sengaja lambat, supaya PIN sulit ditebak oleh
/// orang yang mendapatkan berkasnya.
String _hash(String pin, String salt) {
  final hmac = Hmac(sha256, utf8.encode(pin));
  var block = hmac.convert([...base64.decode(salt), 0, 0, 0, 1]).bytes;
  final result = [...block];
  for (var round = 1; round < 20000; round++) {
    block = hmac.convert(block).bytes;
    for (var i = 0; i < result.length; i++) {
      result[i] ^= block[i];
    }
  }
  return base64.encode(result);
}
