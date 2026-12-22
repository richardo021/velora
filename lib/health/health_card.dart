import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'health.dart';
import 'health_page.dart';

/// Nama sebuah penilaian, dan warna latar serta tulisan lencananya.
({Color color, Color ink, String name}) _look(
  BuildContext context,
  Health? level,
) {
  final colors = ColorScheme.of(context);
  return switch (level) {
    Health.good => (
      color: colors.income,
      ink: colors.onPrimary,
      name: context.t('Sehat', 'Healthy'),
    ),
    Health.watch => (
      color: colors.warning,
      ink: colors.onWarning,
      name: context.t('Cukup baik', 'Fair'),
    ),
    Health.problem => (
      color: colors.error,
      ink: colors.onError,
      name: context.t('Perlu perhatian', 'Needs attention'),
    ),
    null => (
      color: colors.surfaceContainerHighest,
      ink: colors.onSurface,
      name: context.t('Belum bisa dinilai', 'Not checked yet'),
    ),
  };
}

/// Gambar sebuah penilaian: centang, segitiga peringatan, atau tanda bahaya.
class HealthIcon extends StatelessWidget {
  const HealthIcon(this.level, {super.key, required this.size});

  final Health? level;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final color = _look(context, level).color;
    return switch (level) {
      Health.good => Icon(Icons.check_circle, color: color, size: size),
      // Garis tepinya gelap, karena kuning saja samar di atas kartu putih.
      Health.watch => Stack(
        children: [
          Icon(Icons.warning_rounded, color: color, size: size),
          Icon(
            Icons.warning_amber_rounded,
            color: colors.onWarning,
            size: size,
          ),
        ],
      ),
      Health.problem => Icon(Icons.dangerous, color: color, size: size),
      null => Icon(
        Icons.hourglass_empty,
        color: colors.onSurfaceVariant,
        size: size,
      ),
    };
  }
}

/// Nama sebuah penilaian di atas warnanya.
class HealthBadge extends StatelessWidget {
  const HealthBadge(this.level, {super.key, this.style});

  final Health? level;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final (:color, :ink, :name) = _look(context, level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const .all(.circular(16)),
      ),
      child: Text(
        name,
        textAlign: TextAlign.center,
        style: style?.copyWith(color: ink, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Busur tiga bagian, dari perlu perhatian sampai sehat, dengan gambar
/// penilaiannya di tengah.
class HealthGauge extends StatelessWidget {
  const HealthGauge(this.level, {super.key, this.width = 136});

  final Health level;
  final double width;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _Arc(
          // Bagian paling kanan adalah yang terbaik.
          active: Health.values.length - 1 - level.index,
          color: _look(context, level).color,
          track: ColorScheme.of(context).surfaceContainerHighest,
        ),
        child: SizedBox(
          width: width,
          height: width * 0.58,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: HealthIcon(level, size: width * 0.36),
          ),
        ),
      ),
    );
  }
}

class _Arc extends CustomPainter {
  const _Arc({required this.active, required this.color, required this.track});

  final int active;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.1;
    final circle = Rect.fromCircle(
      center: Offset(size.width / 2, size.width / 2),
      radius: (size.width - stroke) / 2,
    );
    const gap = 0.28, part = (pi - 2 * gap) / 3;
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        circle,
        pi + i * (part + gap),
        part,
        false,
        Paint()
          ..color = i == active ? color : track
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_Arc old) =>
      old.active != active || old.color != color || old.track != track;
}

/// Kesehatan keuangan dalam satu kata beserta alasan utamanya.
class HealthCard extends StatelessWidget {
  const HealthCard(this.level, {super.key});

  final Health level;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final reason = context.store.healthChecks
        .firstWhere((check) => check.level == level)
        .reason;
    return Card(
      child: TapRow(
        onTap: () => push<void>(context, const HealthPage()),
        child: Column(
          spacing: 10,
          children: [
            Row(
              children: [
                // Seimbang dengan panahnya, supaya judulnya tepat di tengah.
                if (!isCramped(context)) const SizedBox(width: 24),
                Expanded(
                  child: Text(
                    context.t('Kesehatan keuangan', 'Financial health'),
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                ),
                if (!isCramped(context))
                  Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              ],
            ),
            HealthGauge(level),
            HealthBadge(level, style: text.titleMedium),
            MoneyText(
              reason,
              align: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
