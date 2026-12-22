import 'package:material_ui/material_ui.dart';

import '../accounts/accounts_page.dart';
import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/preferences.dart';
import '../core/store.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/categories_page.dart';
import 'backup_page.dart';
import 'lock.dart';
import 'lock_settings_page.dart';

extension PreferenceNames on Store {
  String languageName(Language language) => switch (language) {
    Language.id => 'Bahasa Indonesia',
    Language.en => 'English',
  };

  String textSizeName(TextSize size) => switch (size) {
    TextSize.normal => 'Normal',
    TextSize.large => t('Besar', 'Large'),
    TextSize.extraLarge => t('Ekstra besar', 'Extra large'),
  };

  String themeName(ThemeMode theme) => switch (theme) {
    ThemeMode.system => t('Ikuti HP', 'Same as phone'),
    ThemeMode.light => t('Terang', 'Light'),
    ThemeMode.dark => t('Gelap', 'Dark'),
  };
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _pick<T extends Enum>(
    BuildContext context, {
    required String key,
    required String title,
    required List<T> values,
    required T value,
    required String Function(T value) name,
    TextStyle? Function(T value)? style,
  }) async {
    final store = context.store;
    final picked = await pickOne(
      context,
      title: title,
      values: values,
      value: value,
      name: name,
      style: style,
    );
    if (picked == null || !context.mounted) return;
    tryTo(context, () => store.set(key, picked.name));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    return MenuPage(
      title: context.t('Setelan', 'Settings'),
      children: [
        CardList(
          children: [
            MenuRow(
              icon: Icons.account_balance_wallet_outlined,
              title: context.t('Akun dan saldo', 'Accounts'),
              detail: context.t(
                'Tunai, bank, dan dompet digital',
                'Cash, bank, and e-wallet',
              ),
              onTap: () => push<void>(context, const AccountsPage()),
            ),
            MenuRow(
              icon: Icons.category_outlined,
              title: context.t('Kategori', 'Categories'),
              detail: context.t(
                'Kelompok uang masuk dan keluar',
                'Groups for money in and out',
              ),
              onTap: () => push<void>(context, const CategoriesPage()),
            ),
          ],
        ),
        Heading(context.t('Tampilan', 'Display')),
        CardList(
          children: [
            PickRow(
              label: context.t('Ukuran tulisan', 'Text size'),
              value: store.textSizeName(store.textSize),
              onTap: () => _pick(
                context,
                key: 'textSize',
                title: context.t('Ukuran tulisan', 'Text size'),
                values: TextSize.values,
                value: store.textSize,
                name: store.textSizeName,
                // Tiap pilihan tampil dalam ukurannya sendiri.
                style: (size) => text.titleMedium?.apply(
                  fontSizeFactor: size.scale / store.textSize.scale,
                ),
              ),
            ),
            PickRow(
              label: context.t('Tema', 'Theme'),
              value: store.themeName(store.theme),
              onTap: () => _pick(
                context,
                key: 'theme',
                title: context.t('Tema', 'Theme'),
                values: ThemeMode.values,
                value: store.theme,
                name: store.themeName,
              ),
            ),
            PickRow(
              label: context.t('Bahasa', 'Language'),
              value: store.languageName(store.language),
              onTap: () => _pick(
                context,
                key: 'language',
                title: context.t('Bahasa', 'Language'),
                values: Language.values,
                value: store.language,
                name: store.languageName,
              ),
            ),
          ],
        ),
        Heading(context.t('Keamanan', 'Security')),
        CardList(
          children: [
            MenuRow(
              icon: Icons.lock_outline,
              title: context.t('Kunci aplikasi', 'App lock'),
              detail: store.hasPin
                  ? context.t('Aktif', 'On')
                  : context.t('Mati', 'Off'),
              onTap: () => push<void>(context, const LockSettingsPage()),
            ),
            MenuRow(
              icon: Icons.save_alt,
              title: context.t('Cadangan', 'Backup'),
              detail: context.t(
                'Simpan atau pulihkan semua catatan',
                'Save or restore all records',
              ),
              onTap: () => push<void>(context, const BackupPage()),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          context.t(
            'Catatan Anda tersimpan di HP ini dan tidak dikirim ke mana pun '
                'oleh aplikasi. Bila cadangan HP aktif, catatannya ikut '
                'tersimpan di akun Google Anda.',
            'Your records stay on this phone and the app does not send them '
                'anywhere. If phone backup is on, they are also kept in your '
                'Google account.',
          ),
          style: text.bodyLarge,
        ),
      ],
    );
  }
}
