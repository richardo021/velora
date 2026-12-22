import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/preferences.dart';
import '../core/widgets.dart';

const _plotHeight = 170.0;
const _axisWidth = 52.0;

/// Di atas ini, nama periode dan angka di tepi grafik mendesak gambarnya.
/// Nilainya selalu tertulis utuh di luar grafik.
const _maxTextScale = 1.4;

/// Jarak antargaris yang bulat, dengan paling banyak lima garis.
int niceStep(int range) {
  for (var power = 1; ; power *= 10) {
    for (final step in [power, 2 * power, 5 * power]) {
      if (step * 4 >= range) return step;
    }
  }
}

/// Grafik uang per periode. Tiap periode bisa dipilih dengan menekannya, atau
/// dengan menggeser jari di atas grafik.
class PeriodChart extends StatelessWidget {
  /// Beberapa batang berdampingan di tiap periode.
  const PeriodChart.bars({
    super.key,
    required this.series,
    required this.colors,
    required this.labels,
    required this.spoken,
    required this.selected,
    required this.onSelect,
  }) : _isLine = false;

  /// Satu garis. Periode tanpa nilai dilewati.
  PeriodChart.line({
    super.key,
    required List<int?> values,
    required Color color,
    required this.labels,
    required this.spoken,
    required this.selected,
    required this.onSelect,
  }) : series = [values],
       colors = [color],
       _isLine = true;

  final List<List<int?>> series;
  final List<Color> colors;

  /// Nama periode, dalam satu atau dua baris pendek.
  final List<(String, String)> labels;

  /// Isi periode untuk pembaca layar.
  final List<String> spoken;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool _isLine;

  /// Berapa periode yang muat di dalam [Panel], masing-masing cukup lebar untuk
  /// ditekan.
  static int count(BuildContext context, Period period) {
    final (most, word) = switch (period) {
      Period.day => (7, 46),
      Period.week => (6, 54),
      Period.month => (6, 46),
      Period.year => (5, 46),
    };
    final scale = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _maxTextScale)
        .scale(1);
    final width =
        MediaQuery.sizeOf(context).width -
        pagePadding(context).horizontal -
        2 * Panel.side -
        _axisWidth * scale;
    return (width ~/ max(48, word * scale)).clamp(3, most);
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: _maxTextScale,
    child: Builder(builder: _chart),
  );

  Widget _chart(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final number = text.bodyMedium!.copyWith(
      fontSize: 14,
      height: 1.2,
      color: colors.onSurfaceVariant,
    );
    final lineHeight = MediaQuery.textScalerOf(context).scale(14) * 1.2;
    final compact = NumberFormat.compact(locale: context.store.language.name);

    final values = [0, for (final line in series) ...line.nonNulls];
    final low = values.reduce(min), high = values.reduce(max);
    final step = niceStep(high - low);
    final bottom = (low / step).floor() * step;
    // Di atas puncaknya selalu ada ruang, paling sedikit seperempat tinggi
    // isinya.
    final reach = high + (high - low) ~/ 4;
    final top = max((reach / step).ceil() * step, bottom + step);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        // Tengah tiap angka sejajar dengan garisnya.
        ExcludeSemantics(
          child: SizedBox(
            width: _axisWidth * lineHeight / (14 * 1.2) - 8,
            height: _plotHeight + lineHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var value = top; value >= bottom; value -= step)
                  SizedBox(
                    height: lineHeight,
                    // Tanpa isi, hanya garis nol yang berarti.
                    child: low == high && value != 0
                        ? null
                        : FittedBox(
                            child: Text(compact.format(value), style: number),
                          ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: lineHeight / 2),
            child: LayoutBuilder(
              builder: (context, room) {
                final slot = room.maxWidth / labels.length;
                return GestureDetector(
                  excludeFromSemantics: true,
                  onHorizontalDragUpdate: (finger) {
                    final i = finger.localPosition.dx ~/ slot;
                    if (i != selected && i >= 0 && i < labels.length) {
                      onSelect(i);
                    }
                  },
                  child: Stack(
                    children: [
                      // Di belakang grafik, supaya periode terpilih tidak
                      // menutupinya.
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        left: slot * selected,
                        width: slot,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: const .all(.circular(12)),
                          ),
                        ),
                      ),
                      TweenAnimationBuilder(
                        // Tumbuh lagi hanya bila waktunya berganti.
                        key: ValueKey((labels.first, labels.last)),
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 520),
                        curve: Curves.easeOutCubic,
                        builder: (context, grown, _) => CustomPaint(
                          size: const Size(double.infinity, _plotHeight),
                          painter: _Marks(
                            series: series,
                            colors: this.colors,
                            isLine: _isLine,
                            selected: selected,
                            grown: grown,
                            bottom: bottom,
                            top: top,
                            step: step,
                            grid: colors.outlineVariant,
                            zero: colors.outline,
                            background: colors.surfaceContainerLowest,
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (i, _) in labels.indexed)
                            Expanded(child: _slot(context, i)),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _slot(BuildContext context, int i) {
    final colors = ColorScheme.of(context);
    final (first, second) = labels[i];
    return Semantics(
      button: true,
      selected: i == selected,
      label: spoken[i],
      onTap: () => onSelect(i),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: const .all(.circular(12)),
          onTap: () => onSelect(i),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(1, _plotHeight + 6, 1, 6),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              decoration: BoxDecoration(
                color: i == selected
                    ? colors.secondary
                    : colors.secondary.withValues(alpha: 0),
                borderRadius: const .all(.circular(10)),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  second.isEmpty ? first : '$first\n$second',
                  textAlign: TextAlign.center,
                  style: TextTheme.of(context).bodyMedium?.copyWith(
                    height: 1.25,
                    fontWeight: i == selected ? FontWeight.w600 : null,
                    color: i == selected
                        ? colors.onSecondary
                        : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Marks extends CustomPainter {
  const _Marks({
    required this.series,
    required this.colors,
    required this.isLine,
    required this.selected,
    required this.grown,
    required this.bottom,
    required this.top,
    required this.step,
    required this.grid,
    required this.zero,
    required this.background,
  });

  final List<List<int?>> series;
  final List<Color> colors;
  final bool isLine;
  final int selected;

  /// Dari 0 sampai 1 selama grafiknya muncul.
  final double grown;
  final int bottom;
  final int top;
  final int step;
  final Color grid;
  final Color zero;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    double y(int value) => size.height * (top - value) / (top - bottom);
    final line = Paint()..strokeWidth = 1;
    for (var value = bottom; value <= top; value += step) {
      canvas.drawLine(
        Offset(0, y(value)),
        Offset(size.width, y(value)),
        line..color = value == 0 ? zero : grid,
      );
    }
    final slot = size.width / series.first.length;
    isLine ? _paintLine(canvas, slot, y) : _paintBars(canvas, slot, y);
  }

  void _paintBars(Canvas canvas, double slot, double Function(int) y) {
    const gap = 2.0;
    final width = min(24.0, (slot - 14) / series.length - gap);
    final group = (width + gap) * series.length - gap;
    for (final (s, values) in series.indexed) {
      for (final (i, value) in values.indexed) {
        if (value == null || value == 0) continue;
        final left = slot * (i + 0.5) - group / 2 + (width + gap) * s;
        // Yang sangat kecil pun tetap terlihat.
        final height = max(y(0) - y(value), 3) * grown;
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            left,
            y(0) - height,
            left + width,
            y(0),
            topLeft: const .circular(5),
            topRight: const .circular(5),
          ),
          Paint()..color = colors[s],
        );
      }
    }
  }

  void _paintLine(Canvas canvas, double slot, double Function(int) y) {
    final color = colors.single;
    final points = {
      for (final (i, value) in series.single.indexed)
        if (value != null) i: Offset(slot * (i + 0.5), y(value)),
    };
    final line = Path()..addPolygon([...points.values], false);
    final floor = y(bottom);
    final area = Path.from(line)
      ..lineTo(points.values.last.dx, floor)
      ..lineTo(points.values.first.dx, floor)
      ..close();
    // Titik terpilih beserta tepinya menonjol 9,5 di bawah garis terbawah.
    final plot = Rect.fromLTRB(
      0,
      0,
      slot * series.single.length * grown,
      floor + 10,
    );
    canvas
      ..save()
      ..clipRect(plot)
      ..drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.28),
              color.withValues(alpha: 0.02),
            ],
          ).createShader(plot),
      )
      ..drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      );
    for (final MapEntry(key: i, value: point) in points.entries) {
      final radius = i == selected ? 7.0 : 4.0;
      canvas
        ..drawCircle(point, radius + 2.5, Paint()..color = background)
        ..drawCircle(point, radius, Paint()..color = color);
    }
    canvas.restore();
  }

  // Halamannya hanya dibangun ulang saat isinya berubah.
  @override
  bool shouldRepaint(_Marks old) => true;
}
