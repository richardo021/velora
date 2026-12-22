import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../accounts/accounts_page.dart';
import '../accounts/hide_balance.dart';
import '../core/app_scope.dart';
import '../core/preferences.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/transaction.dart';

/// Di layar sekecil ini, tempatnya lebih berguna untuk jumlah uangnya.
bool _isSmall(BuildContext context) => MediaQuery.widthOf(context) < 400;

/// Kepala beranda, mulai dari tepi atas layar: tanggal, semua uang yang ada,
/// lalu yang masuk dan keluar bulan ini.
class BalanceHero extends StatelessWidget {
  const BalanceHero({super.key, required this.balance, required this.totals});

  static const _corners = BorderRadius.vertical(bottom: .circular(28));

  final int balance;
  final Totals totals;

  @override
  Widget build(BuildContext context) {
    final side = pagePadding(context).left;
    final colors = ColorScheme.of(context);
    return AnnotatedRegion(
      // Gradasinya gelap di tema mana pun.
      value: systemBarsOver(Brightness.dark),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _corners,
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: 0.28),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: _corners,
          child: TweenAnimationBuilder(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, shown, content) => CustomPaint(
              painter: HeroArt(colors.heroArt, shown),
              child: content,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(side, 10, side, 28),
                  child: Column(
                    children: [
                      _top(context),
                      _total(context),
                      Container(
                        height: 1,
                        margin: const EdgeInsets.symmetric(vertical: 26),
                        decoration: BoxDecoration(gradient: _goldLine(context)),
                      ),
                      _month(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Garis emas yang menghilang di kedua ujungnya.
  static LinearGradient _goldLine(BuildContext context) {
    final gold = ColorScheme.of(context).heroArt.gold;
    return LinearGradient(
      colors: [
        gold.withValues(alpha: 0),
        gold.withValues(alpha: 0.6),
        gold.withValues(alpha: 0),
      ],
    );
  }

  Widget _top(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 16,
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            context.store.longDay(context.store.today),
            style: TextTheme.of(context).titleMedium
                ?.copyWith(color: Colors.white),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: HideBalanceButton(
          style: IconButton.styleFrom(
            foregroundColor: Colors.white,
            // Tidak tembus, supaya benang emasnya tidak mencoret gambarnya.
            backgroundColor: ColorScheme.of(context).heroArt.sheen,
            minimumSize: const Size(52, 32),
            padding: EdgeInsets.zero,
            shape: const StadiumBorder(),
          ),
        ),
      ),
    ],
  );

  Widget _total(BuildContext context) {
    final text = TextTheme.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: const .all(.circular(18)),
          onTap: () => push<void>(context, const AccountsPage()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 20),
            child: Column(
              spacing: 6,
              children: [
                Text(
                  context.t('Saldo', 'Balance'),
                  style: text.titleLarge?.copyWith(
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _CountUp(
                    balance,
                    style: text.displaySmall?.copyWith(
                      fontSize: 48,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _month(BuildContext context) {
    final colors = ColorScheme.of(context);
    // Gambarnya di atas tulisannya bila bersebelahan tidak lagi muat, lalu
    // keduanya bertumpuk bila tulisannya sangat besar.
    final stacked = isCramped(context, under: 270);
    final beside = stacked || !isCramped(context, under: 350);
    final income = _Flow(
      icon: Icons.south_west,
      color: colors.income,
      name: context.t('Masuk Bulan Ini', 'In this month'),
      amount: totals.income,
      beside: beside,
    );
    final expense = _Flow(
      icon: Icons.north_east,
      color: colors.expense,
      name: context.t('Keluar Bulan Ini', 'Out this month'),
      amount: totals.expense,
      beside: beside,
    );
    if (stacked) {
      return Center(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [income, expense],
        ),
      );
    }
    return Row(
      spacing: _isSmall(context) ? 10 : 16,
      children: [
        Expanded(child: Center(child: income)),
        SizedBox(
          height: beside ? 44 : 88,
          child: const VerticalDivider(
            width: 1,
            indent: 0,
            endIndent: 0,
            color: Colors.white24,
          ),
        ),
        Expanded(child: Center(child: expense)),
      ],
    );
  }
}

/// Uang yang masuk atau keluar, dengan gambar yang sama seperti di Riwayat.
class _Flow extends StatelessWidget {
  const _Flow({
    required this.icon,
    required this.color,
    required this.name,
    required this.amount,
    required this.beside,
  });

  final IconData icon;
  final Color color;
  final String name;
  final int amount;

  /// Gambarnya di samping tulisannya, bukan di atasnya.
  final bool beside;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final small = _isSmall(context);
    final image = CircleAvatar(
      radius: beside && small ? 16 : 19,
      backgroundColor: ColorScheme.of(context).surfaceContainerHigh,
      child: Icon(icon, size: small ? 20 : 22, color: color),
    );
    final words = Column(
      crossAxisAlignment: beside
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            name,
            style: text.bodyMedium?.copyWith(fontSize: 14, color: Colors.white),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: _CountUp(
            amount,
            style: text.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
    return MergeSemantics(
      child: beside
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: small ? 8 : 12,
              children: [
                image,
                Flexible(child: words),
              ],
            )
          : Column(spacing: 8, children: [image, words]),
    );
  }
}

/// Jumlah uang yang bergerak ke angkanya: dari nol saat halamannya dibuka, lalu
/// dari angka lama setiap kali berubah.
class _CountUp extends StatelessWidget {
  const _CountUp(this.amount, {required this.style});

  final int amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return TweenAnimationBuilder(
      tween: IntTween(begin: 0, end: amount),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) => Text(
        store.shownBalance(shown),
        style: style,
        // Pembaca layar langsung menyebut angka akhirnya.
        semanticsLabel: spokenMoney(context, store.shownBalance(amount)),
      ),
    );
  }
}

/// Muka kartu saldo: kilau satin yang melintang, dan pita dari benang emas
/// tipis di pojok kanan atas. Pitanya berhenti di atas jumlah uangnya.
class HeroArt extends CustomPainter {
  const HeroArt(this.colors, this.shown);

  final ({Color deep, Color satin, Color sheen, Color gold}) colors;

  /// Seberapa jauh pitanya terbentang, dari 0 sampai 1.
  final double shown;

  @override
  void paint(Canvas canvas, Size size) {
    final (:deep, :satin, :sheen, :gold) = colors;
    final card = Offset.zero & size;
    canvas.drawRect(
      card,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [satin, deep, satin, sheen, satin, deep],
          stops: const [0, 0.22, 0.45, 0.62, 0.78, 1],
        ).createShader(card),
    );

    // Diukur dari pojok kanan atas. Di layar lebar, tingginya yang membatasi.
    final unit = min(size.width, size.height * 1.3);
    final corner = Rect.fromLTWH(
      size.width - unit * 0.62,
      0,
      unit * 0.62,
      unit * 0.36,
    );
    final thread = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..shader = LinearGradient(
        colors: [
          gold.withValues(alpha: 0),
          gold.withValues(alpha: 0.5 * shown),
        ],
      ).createShader(corner);
    const threads = 16;
    for (var i = 0; i < threads; i++) {
      // Benangnya bersilang di tengah, sehingga pitanya tampak terpilin.
      final at = i / (threads - 1), turned = (1 - at) * shown;
      canvas.drawPath(
        Path()
          ..moveTo(corner.left + corner.width * 0.35 * at, 0)
          ..cubicTo(
            corner.left + corner.width * (0.3 + 0.25 * at),
            corner.height * (0.75 * turned),
            corner.left + corner.width * (0.6 + 0.1 * at),
            corner.height * (0.2 + 0.5 * at),
            corner.right,
            corner.height * (0.45 + 0.5 * turned),
          ),
        thread,
      );
    }
  }

  @override
  bool shouldRepaint(HeroArt old) => old.colors != colors || old.shown != shown;
}
