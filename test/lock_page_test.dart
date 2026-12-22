import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/settings/lock.dart';

import 'app_tester.dart';

const _pin = '135790';

void main() {
  setUpApp();

  final ask = find.text('Masukkan PIN');

  /// Aplikasi ditutup lalu dibuka lagi.
  Future<void> reopen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.openApp();
  }

  Future<void> openLockSettings(WidgetTester tester) async {
    await tester.openApp();
    if (ask.evaluate().isNotEmpty) await tester.typePin(_pin);
    await tester.openMenu('Setelan');
    await tester.tapText('Kunci aplikasi');
  }

  testWidgets('PIN dibuat dengan dua kali ketik, lalu diminta tiap dibuka', (
    tester,
  ) async {
    await openLockSettings(tester);
    await tester.tapText('Kunci dengan PIN');
    expect(find.text('Buat PIN 6 angka'), findsOne);
    expect(find.text('Jangan sampai lupa PIN'), findsNothing);
    await tester.typePin(_pin);
    expect(find.text('Ketik sekali lagi'), findsOne);
    await tester.typePin('135791');
    expect(find.text('Kedua PIN berbeda. Ulangi dari awal.'), findsOne);
    expect(store.hasPin, isFalse);
    await tester.typePin(_pin);
    await tester.typePin(_pin);
    expect(find.text('PIN tersimpan'), findsOne);
    expect(phone.hidden, isTrue, reason: 'isi di daftar aplikasi terbuka');

    await reopen(tester);
    expect(ask, findsOne);
    expect(menu('Beranda'), findsNothing);
    await tester.typePin('000000');
    expect(find.text('PIN salah. Coba lagi.'), findsOne);
    await tester.typePin(_pin);
    expect(ask, findsNothing);
    expect(menu('Beranda'), findsOne);
  });

  testWidgets('salah lima kali harus menunggu setengah menit', (tester) async {
    store.setPin(_pin);
    await tester.openApp();
    for (var i = 0; i < 5; i++) {
      await tester.typePin('000000');
    }
    expect(find.text('Terlalu banyak salah. Tunggu 30 detik.'), findsOne);
    await tester.typePin(_pin);
    expect(ask, findsOne);

    now = now.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 30));
    expect(find.textContaining('Terlalu banyak salah'), findsNothing);
    await tester.typePin(_pin);
    expect(ask, findsNothing);
  });

  testWidgets('terkunci lagi setelah semenit, tanpa kehilangan isian', (
    tester,
  ) async {
    store.setPin(_pin);
    await tester.openApp();
    await tester.typePin(_pin);
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '50000');
    await tester.leaveFor(const Duration(seconds: 50));
    expect(ask, findsNothing);
    await tester.leaveFor(const Duration(seconds: 60));
    expect(ask, findsOne);
    expect(find.text('50.000'), findsNothing);
    final semantics = tester.ensureSemantics();
    expect(find.semantics.byLabel(RegExp('Jumlah')), findsNothing);
    semantics.dispose();

    await tester.typePin(_pin);
    expect(find.text('50.000'), findsOne);
  });

  testWidgets('jam HP yang dimundurkan tidak melewati kunci', (tester) async {
    store.setPin(_pin);
    await tester.openApp();
    await tester.typePin(_pin);
    await tester.leaveFor(const Duration(hours: -3));
    expect(ask, findsOne);
  });

  testWidgets('tertutup sebentar oleh jendela lain tidak mengunci', (
    tester,
  ) async {
    store.setPin(_pin);
    await tester.openApp();
    await tester.typePin(_pin);
    await tester.leaveFor(const Duration(seconds: 10));
    now = now.add(const Duration(minutes: 5));
    // Misalnya bilah notifikasi, atau jendela sidik jari yang baru selesai.
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(ask, findsNothing);
  });

  testWidgets('tombol kembali saat terkunci menutup aplikasi, bukan isian', (
    tester,
  ) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    store.setPin(_pin);
    await tester.openApp();
    await tester.typePin(_pin);
    await tester.tapText('Uang keluar');
    await tester.fill('Jumlah', '50000');
    await tester.leaveFor(const Duration(minutes: 2));
    await tester.goBack();
    expect(calls, contains('SystemNavigator.pop'));
    expect(ask, findsOne);
    await tester.typePin(_pin);
    expect(find.text('50.000'), findsOne);
    expect(find.text('Keluar tanpa menyimpan?'), findsNothing);
  });

  testWidgets('foto struk yang datang belakangan tetap di balik kunci', (
    tester,
  ) async {
    store.setPin(_pin);
    phone.pickerDelay = const Duration(seconds: 5);
    await tester.openApp();
    await tester.typePin(_pin);
    await tester.tapText('Scan struk');
    await tester.tap(find.text('Ambil foto'));
    await tester.pump();
    await tester.leaveFor(const Duration(minutes: 2));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(ask, findsOne);
    expect(find.text('Periksa struk'), findsNothing);
    await tester.typePin(_pin);
    expect(find.text('Periksa struk'), findsOne);
  });

  group('sidik jari', () {
    setUp(() {
      store.setPin(_pin);
      phone.fingerprint = true;
    });

    testWidgets('dicoba dulu sebelum dinyalakan, lalu langsung diminta', (
      tester,
    ) async {
      const title = 'Buka dengan sidik jari atau wajah';
      await openLockSettings(tester);
      phone.isOwner = false;
      await tester.tapText(title);
      expect(store.biometrics, isFalse);
      phone.isOwner = true;
      await tester.tapText(title);
      expect(store.biometrics, isTrue);
      expect(phone.unlocks.last, (biometricOnly: true));

      await reopen(tester);
      expect(ask, findsNothing);
      expect(menu('Beranda'), findsOne);
    });

    testWidgets('yang gagal bisa diulang, atau memakai PIN', (tester) async {
      store.set('biometrics', '1');
      phone.isOwner = false;
      await tester.openApp();
      expect(ask, findsOne);
      phone.isOwner = true;
      await tester.tapText('Pakai sidik jari atau wajah');
      expect(ask, findsNothing);
    });

    testWidgets('tidak ditawarkan di HP yang tidak punya', (tester) async {
      phone.fingerprint = false;
      await openLockSettings(tester);
      expect(find.text('Ganti'), findsOne);
      expect(find.textContaining('sidik jari'), findsNothing);
    });
  });

  group('lupa PIN', () {
    setUp(() => store.setPin(_pin));

    testWidgets('pemilik HP menghapusnya dengan kunci layar HP', (
      tester,
    ) async {
      await tester.openApp();
      phone.isOwner = false;
      await tester.tapText('Lupa PIN?');
      expect(ask, findsOne);
      expect(store.hasPin, isTrue);

      phone.isOwner = true;
      await tester.tapText('Lupa PIN?');
      expect(phone.unlocks.last, (biometricOnly: false));
      expect(
        find.text('PIN lama sudah dihapus. Buat yang baru di menu Setelan.'),
        findsOne,
      );
      expect(menu('Beranda'), findsOne);
      expect(store.hasPin, isFalse);
      expect(phone.hidden, isFalse);
    });

    testWidgets('tanpa kunci layar HP, dijelaskan caranya', (tester) async {
      phone.screenLock = false;
      await tester.openApp();
      await tester.tapText('Lupa PIN?');
      await tester.reveal(find.text('HP ini belum memakai kunci layar'));
      expect(phone.unlocks, isEmpty);
      expect(store.hasPin, isTrue);
    });
  });

  testWidgets('mengganti atau mematikan PIN harus tahu yang lama', (
    tester,
  ) async {
    store.setPin(_pin);
    await openLockSettings(tester);
    await tester.tapText('Ganti');
    expect(find.text('PIN sekarang'), findsOne);
    await tester.typePin('000000');
    expect(find.text('PIN salah. Coba lagi.'), findsOne);
    await tester.typePin(_pin);
    await tester.typePin('246802');
    await tester.typePin('246802');
    expect(find.text('PIN tersimpan'), findsOne);
    expect(store.tryPin(_pin), isFalse);
    expect(store.tryPin('246802'), isTrue);

    await tester.tapText('Kunci dengan PIN');
    await tester.typePin('246802');
    expect(find.text('Kunci dimatikan'), findsOne);
    expect(store.hasPin, isFalse);
    expect(phone.hidden, isFalse);
  });

  testWidgets('HP tanpa kunci layar diperingatkan sebelum membuat PIN', (
    tester,
  ) async {
    phone.screenLock = false;
    await openLockSettings(tester);
    await tester.tapText('Kunci dengan PIN');
    expect(find.text('Jangan sampai lupa PIN'), findsOne);
  });
}
