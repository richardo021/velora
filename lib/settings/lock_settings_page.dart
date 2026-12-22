import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/widgets.dart';
import 'lock.dart';
import 'pin_pad.dart';

/// Menyalakan dan mengatur kunci aplikasi.
class LockSettingsPage extends StatefulWidget {
  const LockSettingsPage({super.key});

  @override
  State<LockSettingsPage> createState() => _LockSettingsPageState();
}

class _LockSettingsPageState extends State<LockSettingsPage> {
  bool _hasBiometrics = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  Future<void> _check() async {
    final found = await context.phone.hasBiometrics;
    if (mounted) setState(() => _hasBiometrics = found);
  }

  Future<void> _useBiometrics(bool use) async {
    final store = context.store;
    if (use) {
      // Dicoba sekali, supaya pasti berfungsi saat aplikasi terkunci.
      final works = await context.phone.authenticate(
        title: 'VELORA',
        reason: context.t(
          'Coba sidik jari atau wajah Anda',
          'Try your fingerprint or face',
        ),
        cancel: context.t('Batal', 'Cancel'),
        biometricOnly: true,
      );
      if (!works || !mounted) return;
    }
    tryTo(context, () => store.set('biometrics', use ? '1' : null));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    Widget toggle(String title, bool value, ValueChanged<bool> onChanged) =>
        SwitchListTile(
          contentPadding: EdgeInsets.symmetric(
            horizontal: cardSide(context),
            vertical: 8,
          ),
          title: Text(title, style: text.titleMedium),
          value: value,
          onChanged: onChanged,
        );
    return SubPage(
      title: context.t('Kunci aplikasi', 'App lock'),
      children: [
        Text(
          context.t(
            'PIN diminta tiap kali aplikasi dibuka, dan setelah ditinggal '
                'lebih dari satu menit.',
            'The PIN is asked for each time you open the app, and after you '
                'leave it for more than a minute.',
          ),
          style: text.bodyLarge,
        ),
        const SizedBox(height: 20),
        CardList(
          children: [
            toggle(
              context.t('Kunci dengan PIN', 'Lock with a PIN'),
              store.hasPin,
              (on) => push<void>(context, PinPage(turnOff: !on)),
            ),
            if (store.hasPin) ...[
              if (_hasBiometrics)
                toggle(
                  context.t(
                    'Buka dengan sidik jari atau wajah',
                    'Open with fingerprint or face',
                  ),
                  store.biometrics,
                  _useBiometrics,
                ),
              PickRow(
                label: 'PIN',
                value: context.t('Ganti', 'Change'),
                onTap: () => push<void>(context, const PinPage()),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

enum _Step { current, create, repeat }

/// Membuat, mengganti, atau mematikan PIN.
class PinPage extends StatefulWidget {
  const PinPage({super.key, this.turnOff = false});

  final bool turnOff;

  @override
  State<PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<PinPage> {
  late _Step _step = context.store.hasPin ? _Step.current : _Step.create;
  String? _first;
  bool _different = false;
  bool _hasScreenLock = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  Future<void> _check() async {
    final found = await context.phone.hasScreenLock;
    if (mounted) setState(() => _hasScreenLock = found);
  }

  void _finish(String? pin, String news) {
    if (!tryTo(context, () => context.store.setPin(pin))) return;
    showNews(context, news);
    Navigator.pop(context);
  }

  void _useCurrent() {
    if (widget.turnOff) {
      _finish(null, context.t('Kunci dimatikan', 'App lock is off'));
    } else {
      setState(() => _step = _Step.create);
    }
  }

  void _repeat(String pin) {
    if (pin == _first) {
      _finish(pin, context.t('PIN tersimpan', 'PIN saved'));
    } else {
      setState(() {
        _step = _Step.create;
        _different = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: context.t('Kunci aplikasi', 'App lock'),
    children: [
      if (_step == _Step.create && !_hasScreenLock) ...[
        Message(
          mood: Mood.check,
          title: context.t('Jangan sampai lupa PIN', 'Do not forget your PIN'),
          body: context.t(
            'HP ini belum memakai kunci layar, jadi PIN tidak bisa diganti '
                'bila Anda lupa. Sebaiknya pasang dulu kunci layar di setelan '
                'HP.',
            'This phone has no screen lock, so the PIN cannot be changed if '
                'you forget it. It is better to set a screen lock in your '
                'phone settings first.',
          ),
        ),
        const SizedBox(height: 20),
      ],
      switch (_step) {
        _Step.current => PinCheck(
          title: context.t('PIN sekarang', 'Current PIN'),
          onRight: _useCurrent,
        ),
        _Step.create => PinPad(
          key: const ValueKey(_Step.create),
          title: context.t('Buat PIN 6 angka', 'Choose a 6-digit PIN'),
          problem: _different
              ? context.t(
                  'Kedua PIN berbeda. Ulangi dari awal.',
                  'The two PINs differ. Start again.',
                )
              : null,
          onDone: (pin) => setState(() {
            _first = pin;
            _step = _Step.repeat;
          }),
        ),
        _Step.repeat => PinPad(
          key: const ValueKey(_Step.repeat),
          title: context.t('Ketik sekali lagi', 'Type it once more'),
          onDone: _repeat,
        ),
      },
    ],
  );
}
