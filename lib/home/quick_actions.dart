import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../scan/scan_page.dart';
import '../transactions/transaction.dart';
import '../transactions/transaction_page.dart';

/// Jalan pintas ke tiga hal yang paling sering dilakukan.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    void record(Kind kind) => push<void>(context, TransactionPage(kind: kind));
    final income = _Action(
      icon: Icons.south_west,
      name: context.t('Uang masuk', 'Money in'),
      color: colors.income,
      background: colors.secondaryContainer,
      onTap: () => record(Kind.income),
    );
    final expense = _Action(
      icon: Icons.north_east,
      name: context.t('Uang keluar', 'Money out'),
      color: colors.expense,
      background: Color.alphaBlend(
        colors.expense.withValues(alpha: 0.12),
        colors.surfaceContainerLowest,
      ),
      onTap: () => record(Kind.expense),
    );
    // Scan struk adalah cara mencatat yang paling mudah.
    final scan = _Action(
      icon: Icons.document_scanner_outlined,
      name: context.t('Scan struk', 'Scan receipt'),
      color: colors.onPrimary,
      background: colors.primary,
      isMain: true,
      onTap: () => push<void>(context, const ScanPage()),
    );
    // Tulisan besar tidak muat bertiga, jadi Scan struk selebar halaman.
    if (isCramped(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          scan,
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Expanded(child: income),
                Expanded(child: expense),
              ],
            ),
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final action in [income, scan, expense]) Expanded(child: action),
      ],
    );
  }
}

/// Gambar dengan nama di bawahnya. Bila tulisannya besar, menjadi kotak penuh.
class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.name,
    required this.color,
    required this.background,
    this.isMain = false,
    required this.onTap,
  });

  static const _corners = 20.0;

  final IconData icon;
  final String name;
  final Color color;
  final Color background;
  final bool isMain;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: Pressable(
        radius: _corners,
        onTap: onTap,
        child: isCramped(context) ? _box(context) : _picture(context),
      ),
    ),
  );

  BoxDecoration get _tile => BoxDecoration(
    borderRadius: const .all(.circular(_corners)),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        isMain ? Color.lerp(background, Colors.white, 0.14)! : background,
        background,
      ],
    ),
  );

  Widget _picture(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      spacing: 8,
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: _tile,
          child: Icon(icon, size: 28, color: color),
        ),
        Text(
          name,
          textAlign: TextAlign.center,
          style: TextTheme.of(context).bodyMedium
              ?.copyWith(fontSize: 14, height: 1.25, fontWeight: .w500),
        ),
      ],
    ),
  );

  Widget _box(BuildContext context) {
    final image = Icon(icon, size: 32, color: color);
    final words = Text(
      name,
      textAlign: TextAlign.center,
      style: TextTheme.of(context).titleMedium?.copyWith(
        height: 1.25,
        color: isMain ? color : ColorScheme.of(context).onSurface,
      ),
    );
    return Container(
      decoration: _tile,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
      child: isMain
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 12,
              children: [
                image,
                Flexible(child: words),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [image, words],
            ),
    );
  }
}
