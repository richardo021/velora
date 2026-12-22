import 'dart:math';
import 'dart:ui' show PictureRecorder;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/brand.dart';
import 'package:money_app/accounts/cash_card.dart';
import 'package:money_app/core/theme.dart';
import 'package:money_app/home/balance_hero.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  test('tulisan di atas kartu rekening mudah dibaca', () {
    for (final brand in Brand.values) {
      expect(
        _contrast(brand.ink, brand.color),
        greaterThanOrEqualTo(4.5),
        reason: brand.title,
      );
    }
  });

  testWidgets('tulisan di atas lukisan kartu tunai mudah dibaca', (
    tester,
  ) async {
    // Bentuk di layar biasa dan di layar sempit.
    for (final (width, height) in [(340, 200), (340, 252)]) {
      final drawing = PictureRecorder();
      const CashArt().paint(
        Canvas(drawing),
        Size(width.toDouble(), height.toDouble()),
      );
      final pixels = (await tester.runAsync(() async {
        final image = await drawing.endRecording().toImage(width, height);
        return image.toByteData();
      }))!;
      final side = width * 0.06, bottom = height - side;
      for (final (name, ink, area, enough) in [
        (
          'nama akun',
          Colors.white,
          Rect.fromLTRB(side, side, width - side, side + height * 0.26),
          4.5,
        ),
        (
          'keterangannya',
          Colors.white,
          Rect.fromLTRB(side, height * 0.4, width * 0.4, bottom),
          4.5,
        ),
        // Tulisan besar boleh lebih samar.
        (
          'saldo',
          Colors.white,
          Rect.fromLTRB(side, height * 0.4, width - side, bottom),
          3.0,
        ),
      ]) {
        var least = double.infinity;
        for (var y = area.top.ceil(); y < area.bottom; y++) {
          for (var x = area.left.ceil(); x < area.right; x++) {
            final color = Color(
              0xFF000000 | pixels.getUint32((y * width + x) * 4) >> 8,
            );
            least = min(least, _contrast(ink, color));
          }
        }
        expect(least, greaterThanOrEqualTo(enough), reason: '$name, $height');
      }
    }
  });

  for (final brightness in Brightness.values) {
    final c = appTheme(brightness).colorScheme;
    final page = c.surface, card = c.surfaceContainerLowest;

    test('tulisan mudah dibaca di atas latarnya: ${brightness.name}', () {
      expect(c.brightness, brightness);
      for (final (name, ink, backgrounds) in [
        (
          'tulisan',
          c.onSurface,
          [
            ...[page, card, c.surfaceContainerHigh, c.surfaceContainerHighest],
            // Cahaya di balik bagian atas menu utama.
            c.primaryContainer,
          ],
        ),
        (
          'keterangan',
          c.onSurfaceVariant,
          [
            ...[page, card, c.surfaceContainerHigh, c.surfaceContainerHighest],
            ...[c.secondaryContainer, c.primaryContainer],
          ],
        ),
        (
          'tombol teks',
          c.primary,
          [
            ...[page, card, c.surfaceContainerHigh],
            ...[c.secondaryContainer, c.primaryContainer],
          ],
        ),
        ('hampir habis', c.tertiary, [page, card]),
        ('salah', c.error, [page, card, c.surfaceContainerHigh]),
        ('pemasukan', c.income, [page, card]),
        ('pengeluaran', c.expense, [page, card]),
        ('di atas gradasi', Colors.white, c.hero),
        ('menu bawah yang terbuka', c.onMenuPill, [c.menuPill]),
        ('peringatan', c.onWarning, [c.warning]),
        ('sehat', c.onPrimary, [c.income]),
        ('yang terpilih', c.onSecondary, [c.secondary]),
        ('tombol utama', c.onPrimary, [c.primary]),
        ('tombol salah', c.onError, [c.error]),
        ('latar lembut', c.onPrimaryContainer, [c.primaryContainer]),
        ('menu terpilih', c.onSecondaryContainer, [c.secondaryContainer]),
        ('perlu diperiksa', c.onTertiaryContainer, [c.tertiaryContainer]),
        ('masalah', c.onErrorContainer, [c.errorContainer]),
        ('kabar singkat', c.onInverseSurface, [c.inverseSurface]),
        ('tombol kabar singkat', c.inversePrimary, [c.inverseSurface]),
      ]) {
        for (final background in backgrounds) {
          expect(
            _contrast(ink, background),
            greaterThanOrEqualTo(4.5),
            reason: '$name $ink di atas $background',
          );
        }
      }
    });

    testWidgets('tulisan di kartu saldo mudah dibaca: ${brightness.name}', (
      tester,
    ) async {
      const width = 411, height = 350;
      final drawing = PictureRecorder();
      HeroArt(
        c.heroArt,
        1,
      ).paint(Canvas(drawing), Size(width.toDouble(), height.toDouble()));
      final pixels = (await tester.runAsync(() async {
        final image = await drawing.endRecording().toImage(width, height);
        return image.toByteData();
      }))!;
      var least = double.infinity;
      for (var i = 0; i < width * height; i++) {
        final color = Color(0xFF000000 | pixels.getUint32(i * 4) >> 8);
        // Benangnya hanya di atas jumlah uangnya, di kanan tanggalnya.
        final onText = i ~/ width > 150 || i % width < width * 0.5;
        if (onText) least = min(least, _contrast(Colors.white, color));
      }
      expect(least, greaterThanOrEqualTo(4.5));
    });

    test('jumlah warnanya sedikit: ${brightness.name}', () {
      expect(
        {
          c.primary,
          c.secondary,
          c.income,
          c.expense,
          c.error,
          c.tertiary,
        }.length,
        lessThanOrEqualTo(4),
      );
    });

    test('batang, garis tepi, dan gambar terlihat: ${brightness.name}', () {
      for (final mark in [
        ...[c.income, c.expense],
        // Potongan grafik lingkaran, juga latar gambar yang sewarna kartu.
        for (var count = 1; count <= 6; count++)
          for (var i = 0; i < count; i++) c.slice(i, count),
      ]) {
        expect(_contrast(mark, card), greaterThanOrEqualTo(3));
      }
      for (final background in [page, card]) {
        expect(_contrast(c.outline, background), greaterThanOrEqualTo(3));
      }
    });
  }
}
