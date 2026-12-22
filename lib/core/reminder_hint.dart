import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'widgets.dart';

/// Ajakan mengizinkan pemberitahuan. Hilang sendiri setelah diizinkan.
class ReminderHint extends StatefulWidget {
  const ReminderHint({super.key});

  @override
  State<ReminderHint> createState() => _ReminderHintState();
}

class _ReminderHintState extends State<ReminderHint> {
  bool _allowed = true;

  // Terpanggil juga saat kembali dari setelan HP, karena catatan disegarkan
  // setiap aplikasi dibuka lagi.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  Future<void> _check() async {
    final allowed = await context.phone.mayNotify;
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _allow() async {
    final phone = context.phone;
    if (!await phone.askToNotify()) await phone.openNotificationSettings();
    if (mounted) await _check();
  }

  @override
  Widget build(BuildContext context) => _allowed
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Message(
            mood: Mood.check,
            title: context.t('Pengingat belum aktif', 'Reminders are off'),
            body: context.t(
              'Izinkan pemberitahuan, supaya HP mengingatkan Anda pada '
                  'waktunya.',
              'Allow notifications so your phone can remind you in time.',
            ),
            action: (
              label: context.t('Aktifkan pengingat', 'Turn on reminders'),
              onPressed: _allow,
            ),
          ),
        );
}
