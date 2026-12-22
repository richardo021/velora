import 'dart:ui' as ui show Gradient;

import 'package:material_ui/material_ui.dart';

/// Muka kartu tunai: biru malam ke ungu, dengan dua lingkaran besar. Dilukis,
/// bukan gambar, supaya tajam di ukuran apa pun.
class CashArt extends CustomPainter {
  const CashArt();

  @override
  void paint(Canvas canvas, Size size) {
    // Semua ukuran di bawah untuk kartu 1636×660. Di kartu yang lebih tinggi,
    // lukisannya ikut memanjang.
    const w = 1636.0, h = 660.0;
    const card = Rect.fromLTWH(0, 0, w, h);
    canvas.scale(size.width / w, size.height / h);

    void glow(Offset center, double reach, Color color) => canvas.drawRect(
      card,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          reach,
          [
            for (final share in [1.0, 0.62, 0.26, 0.07, 0.0])
              color.withValues(alpha: share),
          ],
          const [0, 0.25, 0.5, 0.75, 1],
        ),
    );

    canvas.drawRect(
      card,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(w, 0),
          const [
            Color(0xFF052059),
            Color(0xFF041D58),
            Color(0xFF031E64),
            Color(0xFF0C1A72),
            Color(0xFF0A187D),
            Color(0xFF2214B2),
            Color(0xFF7D1EFF),
          ],
          const [0, 0.3, 0.5, 0.625, 0.75, 0.875, 1],
        ),
    );
    glow(const Offset(-12, -107), 775, const Color(0xFF417AFF));
    glow(const Offset(1551, 500), 549, const Color(0xFFA42AFF));
    canvas
      ..drawCircle(
        const Offset(889, -311),
        652,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(w, 0),
            const [
              Color(0x000C2181),
              Color(0xFF0C2181),
              Color(0xFF3B23C4),
              Color(0xFF6628FF),
            ],
            const [0.45, 0.625, 0.75, 0.89],
          ),
      )
      ..drawCircle(
        const Offset(1690, 1047),
        683,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(1627, 370),
            501,
            const [
              Color(0xFFC959FA),
              Color(0xFF8C34FF),
              Color(0xFF5B21F0),
              Color(0xFF4425DC),
            ],
            const [0, 0.35, 0.65, 1],
          ),
      );
  }

  @override
  bool shouldRepaint(CashArt old) => false;
}
