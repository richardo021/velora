import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/settings/lock.dart';

import 'helpers.dart';

void main() {
  var now = DateTime(2026, 12, 20, 14, 30);
  setUp(() => now = DateTime(2026, 12, 20, 14, 30));

  test('hanya PIN yang benar yang membuka', () {
    final store = newStore();
    expect(store.hasPin, isFalse);
    store.setPin('135790');
    expect(store.hasPin, isTrue);
    expect(store.tryPin('135791'), isFalse);
    expect(store.tryPin('135790'), isTrue);
    store.setPin(null);
    expect(store.hasPin, isFalse);
  });

  test('PIN tidak disimpan apa adanya, dan PIN sama tampak berbeda', () {
    final a = newStore()..setPin('135790');
    final b = newStore()..setPin('135790');
    expect(a.setting('pin'), isNot(contains('135790')));
    expect(a.setting('pin'), isNot(b.setting('pin')));
  });

  test('setelah lima kali salah, harus menunggu setengah menit', () {
    final store = newStore(now: () => now)..setPin('135790');
    for (var i = 0; i < 4; i++) {
      store.tryPin('000000');
      expect(store.pinWait, Duration.zero);
    }
    store.tryPin('000000');
    expect(store.pinWait, const Duration(seconds: 30));
    expect(store.tryPin('135790'), isFalse, reason: 'masih harus menunggu');
    now = now.add(const Duration(seconds: 30));
    expect(store.pinWait, Duration.zero);
    expect(store.tryPin('135790'), isTrue);
    store.tryPin('000000');
    expect(store.pinWait, Duration.zero, reason: 'hitungan mulai dari awal');
  });

  test('salah lagi setelah menunggu berarti menunggu lagi', () {
    final store = newStore(now: () => now)..setPin('135790');
    for (var i = 0; i < 5; i++) {
      store.tryPin('000000');
    }
    now = now.add(const Duration(seconds: 31));
    store.tryPin('000000');
    expect(store.pinWait, const Duration(seconds: 30));
  });

  test('jam HP yang dimundurkan tidak membuat menunggu selamanya', () {
    final store = newStore(now: () => now)..setPin('135790');
    for (var i = 0; i < 5; i++) {
      store.tryPin('000000');
    }
    now = now.subtract(const Duration(days: 3));
    expect(store.pinWait, const Duration(seconds: 30));
  });

  test('penyimpanan yang penuh tidak mengunci pemiliknya di luar', () {
    final store = newStore()
      ..setPin('135790')
      ..tryPin('000000');
    store.db.execute('PRAGMA query_only = ON');
    expect(store.tryPin('000000'), isFalse);
    expect(store.tryPin('135790'), isTrue);
  });

  test('sidik jari ikut mati bila PIN dimatikan', () {
    final store = newStore()..setPin('135790');
    store.set('biometrics', '1');
    expect(store.biometrics, isTrue);
    store.setPin(null);
    expect(store.biometrics, isFalse);
  });
}
