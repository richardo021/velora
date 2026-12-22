import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'core/app_scope.dart';
import 'core/open_store.dart';
import 'core/phone.dart';
import 'core/preferences.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'core/widgets.dart';
import 'recurring/reminders.dart';
import 'settings/lock.dart';
import 'settings/lock_page.dart';
import 'shell.dart';

/// Setelah ditinggal selama ini, aplikasi terkunci lagi.
const _lockAfter = Duration(minutes: 1);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await start(Phone());
}

Future<void> start(Phone phone) async {
  final folder = await phone.folder();
  try {
    runApp(VeloraApp(store: openStore(folder), phone: phone));
  } on SqliteException {
    runApp(_CannotOpen(onRetry: () => start(phone)));
  }
}

/// Penyimpanan HP penuh atau bermasalah, jadi catatannya belum bisa dibuka.
class _CannotOpen extends StatelessWidget {
  const _CannotOpen({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VELORA',
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Builder(
        builder: (context) => SafeArea(
          child: ListView(
            padding: pagePadding(context),
            children: [
              Message(
                mood: Mood.problem,
                title: 'VELORA belum bisa dibuka',
                // Pilihan bahasanya tersimpan bersama catatan itu.
                body:
                    'Penyimpanan HP mungkin penuh. Hapus beberapa foto atau '
                    'aplikasi, lalu coba lagi. Catatan Anda tidak diubah.\n\n'
                    'Your phone storage may be full. Delete some photos or '
                    'apps, then try again. Your records were not changed.',
                action: (label: 'Coba lagi', onPressed: onRetry),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class VeloraApp extends StatefulWidget {
  const VeloraApp({super.key, required this.store, required this.phone});

  final Store store;
  final Phone phone;

  @override
  State<VeloraApp> createState() => _VeloraAppState();
}

class _VeloraAppState extends State<VeloraApp> with WidgetsBindingObserver {
  late final _store = widget.store;
  late bool _locked = _store.hasPin;
  bool _hidden = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    // Terdaftar sebelum MaterialApp, jadi tombol kembali sampai di sini dulu.
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_tellPhone);
    _tellPhone();
  }

  @override
  void dispose() {
    _store.removeListener(_tellPhone);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Menyamakan pengingat dan kerahasiaan di HP dengan catatan sekarang.
  void _tellPhone() {
    widget.phone.remind(_store.reminderChannel, _store.reminders);
    if (_hidden == _store.hasPin) return;
    _hidden = _store.hasPin;
    widget.phone.hideInRecents(_hidden);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _leftAt = _store.now();
    if (state != AppLifecycleState.resumed) return;
    if (_leftAt case final leftAt? when _store.hasPin) {
      // Jam HP bisa dimundurkan untuk menghindari kunci.
      final away = _store.now().difference(leftAt).abs();
      if (away >= _lockAfter) setState(() => _locked = true);
    }
    // Keadaan ini juga datang saat bilah notifikasi atau jendela sidik jari
    // menutup, padahal aplikasinya tidak ditinggal.
    _leftAt = null;
    // Hari bisa berganti selama aplikasi tidak dibuka.
    _store.refresh();
  }

  @override
  Future<bool> didPopRoute() async {
    if (!_locked) return false;
    // Halaman di balik kunci tidak boleh ikut tertutup.
    await SystemNavigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) => AppScope(
    store: _store,
    phone: widget.phone,
    child: Builder(
      builder: (context) => MaterialApp(
        title: 'VELORA',
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: context.store.theme,
        locale: Locale(context.store.language.name),
        supportedLocales: [for (final l in Language.values) Locale(l.name)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: _textScaler(context)),
          // Kuncinya menutupi semua halaman, bukan halaman tersendiri. Dengan
          // begitu hasil foto yang datang belakangan tetap di baliknya, dan
          // isian yang belum tersimpan tidak hilang.
          child: AnnotatedRegion(
            value: systemBarsOver(
              Theme.brightnessOf(context),
              bottom: ColorScheme.of(context).surface,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Offstage(
                  offstage: _locked,
                  child: ExcludeFocus(excluding: _locked, child: child!),
                ),
                if (_locked)
                  LockPage(onUnlock: () => setState(() => _locked = false)),
              ],
            ),
          ),
        ),
        home: const Shell(),
      ),
    ),
  );

  /// Ukuran tulisan HP dikalikan pilihan di Setelan. Paling besar dua kali
  /// lipat, dan kurang dari itu di layar sempit, supaya kata yang panjang dan
  /// jumlah uang tetap muat di satu baris.
  TextScaler _textScaler(BuildContext context) {
    final phone = MediaQuery.textScalerOf(context).scale(18) / 18;
    final most = min(2.0, MediaQuery.sizeOf(context).width / 200);
    return TextScaler.linear(min(most, phone * _store.textSize.scale));
  }
}
