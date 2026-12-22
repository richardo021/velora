import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_scope.dart';
import 'core/theme.dart';
import 'core/widgets.dart';
import 'home/home_page.dart';
import 'plans/plans_page.dart';
import 'reports/report_page.dart';
import 'scan/scan_page.dart';
import 'settings/settings_page.dart';
import 'transactions/history_page.dart';
import 'transactions/transaction_page.dart';

/// Lima menu utama dan perpindahannya.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const _home = 0, _history = 1;

  int _menu = _home;

  @override
  void initState() {
    super.initState();
    _recoverPhoto();
  }

  /// Android kadang menutup aplikasi selama kamera terbuka. Fotonya tetap
  /// dibaca saat aplikasi terbuka lagi.
  Future<void> _recoverPhoto() async {
    final photo = (await ImagePicker().retrieveLostData()).file;
    if (photo != null && mounted) {
      await push<void>(context, ScanPage(photo: photo.path));
    }
  }

  void _go(int menu) => setState(() => _menu = menu);

  @override
  Widget build(BuildContext context) {
    final menus = [
      (
        Icons.home_outlined,
        context.t('Beranda', 'Home'),
        HomePage(onSeeAll: () => _go(_history)),
      ),
      (
        Icons.receipt_long_outlined,
        context.t('Riwayat', 'History'),
        const HistoryPage(),
      ),
      (
        Icons.event_note_outlined,
        context.t('Rencana', 'Plans'),
        const PlansPage(),
      ),
      (
        Icons.bar_chart_outlined,
        context.t('Laporan', 'Reports'),
        const ReportPage(),
      ),
      (
        Icons.settings_outlined,
        context.t('Setelan', 'Settings'),
        const SettingsPage(),
      ),
    ];
    final (_, _, page) = menus[_menu];
    return PopScope<Object?>(
      canPop: _menu == _home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_home);
      },
      child: Scaffold(
        body: Glow(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            // Yang lama menghilang dulu, baru yang baru muncul.
            switchInCurve: const Interval(0.35, 1, curve: Curves.easeOut),
            switchOutCurve: const Interval(0.65, 1, curve: Curves.easeIn),
            child: KeyedSubtree(key: ValueKey(_menu), child: page),
          ),
        ),
        floatingActionButton: _menu == _history
            ? FloatingActionButton(
                onPressed: () => push<void>(context, const TransactionPage()),
                // Dibacakan pembaca layar, karena tombolnya hanya bergambar.
                tooltip: context.t('Catat', 'Add record'),
                child: const Icon(Icons.add_rounded),
              )
            : null,
        bottomNavigationBar: _MenuBar(
          menus: [for (final (icon, name, _) in menus) (icon, name)],
          open: _menu,
          onOpen: _go,
        ),
      ),
    );
  }
}

/// Menu bawah, hanya bergambar. Namanya dibacakan pembaca layar, dan tampil saat
/// gambarnya ditekan lama.
class _MenuBar extends StatelessWidget {
  const _MenuBar({
    required this.menus,
    required this.open,
    required this.onOpen,
  });

  static const _height = 48.0;

  final List<(IconData, String)> menus;
  final int open;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return AnnotatedRegion(
      value: systemBarsOver(
        colors.brightness,
        bottom: colors.surfaceContainerLowest,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Stack(
                children: [
                  // Satu latar yang bergeser ke menu yang ditekan.
                  Positioned.fill(
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment(
                        2 * open / (menus.length - 1) - 1,
                        0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / menus.length,
                        child: Center(
                          child: Container(
                            key: const ValueKey('menu terbuka'),
                            width: 60,
                            height: _height,
                            decoration: ShapeDecoration(
                              color: colors.menuPill,
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < menus.length; i++)
                        Expanded(child: _button(context, i)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _button(BuildContext context, int i) {
    final colors = ColorScheme.of(context);
    final (icon, name) = menus[i];
    final isOpen = i == open;
    final place = MaterialLocalizations.of(context)
        .tabLabel(tabIndex: i + 1, tabCount: menus.length);
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: isOpen,
        label: '$name\n$place',
        child: Tooltip(
          message: name,
          excludeFromSemantics: true,
          preferBelow: false,
          child: InkWell(
            customBorder: const StadiumBorder(),
            // Latar yang bergeser sudah menjawab sentuhan. Hanya pengguna papan
            // ketik yang masih perlu melihat menu mana yang disorot.
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.focused)
                  ? colors.onSurface.withValues(alpha: 0.12)
                  : Colors.transparent,
            ),
            onTap: () => onOpen(i),
            child: SizedBox(
              height: _height,
              child: Icon(
                icon,
                size: 28,
                color: isOpen ? colors.onMenuPill : colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
