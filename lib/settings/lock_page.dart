import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/form_page.dart';
import '../core/widgets.dart';
import 'lock.dart';
import 'pin_pad.dart';

/// Menutupi aplikasi sampai PIN atau sidik jarinya benar.
class LockPage extends StatefulWidget {
  const LockPage({super.key, required this.onUnlock});

  final VoidCallback onUnlock;

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  bool _needsScreenLock = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.store.biometrics) _askBiometrics();
    });
  }

  Future<bool> _authenticate({required bool biometricOnly}) =>
      context.phone.authenticate(
        title: 'VELORA',
        reason: context.t(
          'Pastikan ini benar Anda',
          'Confirm that this is you',
        ),
        cancel: context.t('Batal', 'Cancel'),
        biometricOnly: biometricOnly,
      );

  Future<void> _askBiometrics() async {
    if (await _authenticate(biometricOnly: true) && mounted) widget.onUnlock();
  }

  /// Pemilik HP bisa membuktikan dirinya dengan kunci layar HP.
  Future<void> _forgot() async {
    final hasScreenLock = await context.phone.hasScreenLock;
    if (!mounted) return;
    setState(() => _needsScreenLock = !hasScreenLock);
    if (!hasScreenLock) return;
    if (!await _authenticate(biometricOnly: false) || !mounted) return;
    if (!tryTo(context, () => context.store.setPin(null))) return;
    showNews(
      context,
      context.t(
        'PIN lama sudah dihapus. Buat yang baru di menu Setelan.',
        'Your old PIN is gone. Make a new one in Settings.',
      ),
    );
    widget.onUnlock();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: pagePadding(context),
            child: Column(
              children: [
                Icon(Icons.lock_outline, size: 40, color: colors.primary),
                const SizedBox(height: 12),
                PinCheck(
                  title: context.t('Masukkan PIN', 'Enter your PIN'),
                  onRight: widget.onUnlock,
                ),
                const SizedBox(height: 20),
                if (context.store.biometrics)
                  TextButton.icon(
                    onPressed: _askBiometrics,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(
                      context.t(
                        'Pakai sidik jari atau wajah',
                        'Use fingerprint or face',
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: _forgot,
                  child: Text(context.t('Lupa PIN?', 'Forgot PIN?')),
                ),
                if (_needsScreenLock)
                  Message(
                    mood: Mood.check,
                    title: context.t(
                      'HP ini belum memakai kunci layar',
                      'This phone has no screen lock',
                    ),
                    body: context.t(
                      'Pasang dulu kunci layar di setelan HP, lalu tekan Lupa '
                          'PIN lagi. Dengan begitu aplikasi tahu ini benar '
                          'Anda.',
                      'Set a screen lock in your phone settings, then tap '
                          'Forgot PIN again. That is how the app knows it is '
                          'you.',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
