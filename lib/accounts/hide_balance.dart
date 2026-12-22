import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/form_page.dart';
import '../core/preferences.dart';

/// Tombol mata: menutup saldo dan isi semua kartu akun, atau menampilkannya.
class HideBalanceButton extends StatelessWidget {
  const HideBalanceButton({super.key, this.style});

  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final hidden = store.hidesBalance;
    return IconButton(
      style: style,
      tooltip: hidden
          ? context.t('Tampilkan saldo', 'Show balance')
          : context.t('Sembunyikan saldo', 'Hide balance'),
      onPressed: () =>
          tryTo(context, () => store.set('hideBalance', hidden ? null : '1')),
      icon: Icon(
        hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
    );
  }
}
