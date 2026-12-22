import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import 'lock.dart';

/// Papan angka untuk mengetik PIN.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    this.problem,
    required this.onDone,
  });

  final String title;
  final String? problem;

  /// Dipanggil setelah angka terakhir. Kosong mematikan tombolnya.
  final ValueChanged<String>? onDone;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _typed = '';

  Future<void> _type(String digit) async {
    if (_typed.length == pinLength) return;
    setState(() => _typed += digit);
    if (_typed.length < pinLength) return;
    // Memeriksa PIN sengaja berat. Titik terakhir tampil dulu sebelum itu.
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    final pin = _typed;
    setState(() => _typed = '');
    widget.onDone?.call(pin);
  }

  void _erase() {
    if (_typed.isEmpty) return;
    setState(() => _typed = _typed.substring(0, _typed.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final enabled = widget.onDone != null;
    final ink = enabled ? colors.onSurface : colors.onSurfaceVariant;

    Widget key(String label, VoidCallback onTap, Widget child) => Expanded(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        onTap: enabled ? onTap : null,
        excludeSemantics: true,
        child: Material(
          color: colors.surfaceContainerLowest,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: const .all(.circular(20)),
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Center(heightFactor: 1, child: child),
            ),
          ),
        ),
      ),
    );
    Widget digit(String digit) => key(
      digit,
      () => _type(digit),
      Text(digit, style: text.headlineSmall?.copyWith(color: ink)),
    );

    return Column(
      children: [
        Semantics(
          header: true,
          child: Text(
            widget.title,
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        // Tempatnya tetap ada, supaya tombol tidak bergeser saat salah.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 28),
          child: Semantics(
            liveRegion: true,
            child: Text(
              widget.problem ?? '',
              style: text.bodyLarge?.copyWith(color: colors.error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          label: context.t(
            '${_typed.length} dari $pinLength angka terisi',
            '${_typed.length} of $pinLength digits entered',
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              for (var i = 0; i < pinLength; i++)
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _typed.length ? colors.primary : null,
                    border: Border.all(color: colors.primary, width: 2),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            spacing: 12,
            children: [
              for (final row in ['123', '456', '789'])
                Row(
                  spacing: 12,
                  children: [for (final char in row.split('')) digit(char)],
                ),
              Row(
                spacing: 12,
                children: [
                  const Spacer(),
                  digit('0'),
                  key(
                    context.t('Hapus angka terakhir', 'Delete last digit'),
                    _erase,
                    Icon(Icons.backspace_outlined, size: 28, color: ink),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Meminta PIN yang sekarang. Setelah beberapa kali salah, harus menunggu.
class PinCheck extends StatefulWidget {
  const PinCheck({super.key, required this.title, required this.onRight});

  final String title;
  final VoidCallback onRight;

  @override
  State<PinCheck> createState() => _PinCheckState();
}

class _PinCheckState extends State<PinCheck> {
  bool _wrong = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _check(String pin) {
    if (context.store.tryPin(pin)) return widget.onRight();
    setState(() => _wrong = true);
  }

  @override
  Widget build(BuildContext context) {
    final wait = context.store.pinWait;
    final seconds = (wait.inMilliseconds / 1000).ceil();
    _timer?.cancel();
    if (wait > Duration.zero) _timer = Timer(wait, () => setState(() {}));
    return PinPad(
      title: widget.title,
      problem: wait > Duration.zero
          ? context.t(
              'Terlalu banyak salah. Tunggu $seconds detik.',
              'Too many wrong tries. Wait $seconds seconds.',
            )
          : _wrong
          ? context.t('PIN salah. Coba lagi.', 'Wrong PIN. Try again.')
          : null,
      onDone: wait > Duration.zero ? null : _check,
    );
  }
}
