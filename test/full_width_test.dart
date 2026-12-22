import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/core/fields.dart';
import 'package:money_app/core/widgets.dart';

import 'app_tester.dart';
import 'helpers.dart';

/// Tepi kiri, kanan, dan atas dibandingkan sampai setengah titik layar.
Matcher _at(double place) => moreOrLessEquals(place, epsilon: 0.5);

extension on WidgetTester {
  /// Tempat tiap tombol di pilihan yang memuat [name], baris demi baris.
  List<List<Rect>> rowsWith(String name) {
    final buttons = find.descendant(
      of: find.ancestor(
        of: find.text(name),
        matching: find.byWidgetPredicate((widget) => widget is Choices),
      ),
      matching: find.byType(InkWell),
    );
    final rows = <double, List<Rect>>{};
    for (var i = 0; i < buttons.evaluate().length; i++) {
      final place = getRect(buttons.at(i));
      rows.putIfAbsent(place.top, () => []).add(place);
    }
    return rows.values.toList();
  }

  /// Tiap baris penuh dari tepi ke tepi, dan tombolnya sama besar.
  void expectFullRows(String name) {
    final field = getRect(find.byType(TextField).first);
    for (final row in rowsWith(name)) {
      // Pilihan sebaris punya bingkai setebal 4.
      expect(row.first.left, inInclusiveRange(field.left, field.left + 4));
      expect(row.last.right, inInclusiveRange(field.right - 4, field.right));
      for (final button in row) {
        expect(button.width, _at(row.first.width));
        expect(button.height, _at(row.first.height));
        expect(button.height, greaterThanOrEqualTo(47.99));
      }
    }
  }

  /// Jarak terlebar antara dua kata yang sebaris di [text], dan jarak terjauh
  /// dari ujung baris ke tepi kanan. Baris terakhir tidak ikut dihitung.
  ({double gap, double short}) linesOf(String text) {
    final paragraph = renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );
    final words = [
      for (final word in RegExp(r'\S+').allMatches(text))
        paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: word.start, extentOffset: word.end),
            )
            .single
            .toRect(),
    ];
    var gap = 0.0, short = 0.0;
    for (var i = 1; i < words.length; i++) {
      final sameLine = words[i].left > words[i - 1].left;
      if (sameLine) {
        gap = max(gap, words[i].left - words[i - 1].right);
      } else {
        short = max(short, paragraph.size.width - words[i - 1].right);
      }
    }
    return (gap: gap, short: short);
  }
}

const _screens = [
  (Size(411, 891), 1.0),
  (Size(393, 851), 1.0),
  (Size(360, 640), 1.0),
  (Size(320, 568), 2.0),
  (Size(891, 411), 1.0),
  (Size(800, 1280), 1.3),
];

void main() {
  setUpApp();

  for (final (size, systemText) in _screens) {
    final screen = '${size.width}, $systemText';

    testWidgets('tombol pilihan penuh sampai tepi kiri dan kanan: $screen', (
      tester,
    ) async {
      await tester.openApp(size: size, systemText: systemText);
      await tester.tapText('Uang keluar');
      tester
        ..expectFullRows('Pengeluaran')
        ..expectFullRows('Transportasi');
      if (systemText == 1) {
        expect(tester.rowsWith('Pengeluaran'), hasLength(1));
        expect(tester.rowsWith('Utang'), hasLength(1));
        // Bukan satu tombol per baris, karena delapan kategori jadi panjang.
        expect(tester.rowsWith('Transportasi').first.length, greaterThan(1));
      }
      await tester.goBack();

      await tester.openMenu('Rencana');
      await tester.tapText('Anggaran');
      await tester.tapText('Tambah anggaran');
      tester
        ..expectFullRows('Semua')
        ..expectFullRows('Sebulan');
      await tester.goBack();
      await tester.goBack();
      await tester.tapText('Transaksi rutin');
      await tester.tapText('Tambah');
      tester
        ..expectFullRows('Pemasukan')
        ..expectFullRows('Tiap bulan');
      await tester.goBack();
      await tester.goBack();

      await tester.openMenu('Setelan');
      await tester.tapText('Kategori');
      await tester.tapText('Tambah kategori');
      final field = tester.getRect(find.byType(TextField).first);
      final pictures = [
        for (final picture in find.byType(IconButton).evaluate())
          if (picture.findAncestorWidgetOfExactType<GridView>() != null)
            tester.getRect(find.byWidget(picture.widget)),
      ];
      expect(pictures.first.left, _at(field.left));
      expect(pictures.map((p) => p.right).reduce(max), _at(field.right));
      for (final picture in pictures) {
        expect(picture.width, _at(pictures.first.width));
        expect(picture.height, _at(picture.width));
        expect(picture.width, greaterThanOrEqualTo(48));
      }
    });

    testWidgets(
      'pertanyaan dengan dua tombol rata dari tepi ke tepi: $screen',
      (tester) async {
        store.spend(70000, note: 'Bensin');
        await tester.openApp(size: size, systemText: systemText);
        await tester.tapText('Bensin');

        /// Memeriksa pop-up yang terbuka, lalu mengembalikan tempat kedua
        /// tombolnya.
        List<Rect> ask(String title, List<String> buttons) {
          final popUp = find.byType(Dialog);
          final dialog = tester.getRect(
            find.descendant(of: popUp, matching: find.byType(Material)).first,
          );
          final places = [
            for (final button in buttons)
              tester.getRect(
                find.ancestor(
                  of: find.text(button),
                  matching: find.byWidgetPredicate(
                    (w) => w is ButtonStyleButton,
                  ),
                ),
              ),
          ];
          final left = tester
              .getRect(find.descendant(of: popUp, matching: find.text(title)))
              .left;
          // Di HP yang direbahkan, kalendernya di sebelah kanan kedua tombol.
          final calendar = find.byType(CalendarDatePicker);
          final beside =
              calendar.evaluate().isNotEmpty && size.width > size.height * 2;
          final right = beside
              ? places.last.right
              : dialog.right - (left - dialog.left);
          if (beside) {
            expect(right, lessThanOrEqualTo(tester.getRect(calendar).left));
          }
          expect(left - dialog.left, inInclusiveRange(14, 24));
          // Jarak ke bawah selega jarak ke samping.
          final below = dialog.bottom - places.map((p) => p.bottom).reduce(max);
          expect(below, inInclusiveRange(14, 24));
          final sameRow = places.first.top == places.last.top;
          if (sameRow) {
            expect(places.first.left, _at(left));
            expect(places.last.right, _at(right));
            expect(places.first.right, lessThanOrEqualTo(places.last.left - 8));
          } else {
            for (final place in places) {
              expect(place.left, _at(left));
              expect(place.right, _at(right));
            }
          }
          expect(places.first.width, _at(places.last.width));
          expect(places.first.height, _at(places.last.height));
          return places;
        }

        await tester.tapText('Hapus catatan');
        final [delete, cancel] = ask('Hapus catatan ini?', ['Hapus', 'Batal']);
        if (systemText == 1) expect(delete.top, cancel.top);
        await tester.tapText('Batal');
        expect(find.text('Hapus catatan ini?'), findsNothing);

        await tester.fill('Keterangan', 'Bensin motor');
        await tester.goBack();
        ask('Keluar tanpa menyimpan?', ['Keluar', 'Lanjut mengisi']);
        await tester.tapText('Lanjut mengisi');

        await tester.tapText('Tanggal');
        final [no, yes] = ask('Tanggal', ['Batal', 'Pilih']);
        expect(no.top, yes.top);
        await tester.tapText('Pilih');
        expect(find.byType(CalendarDatePicker), findsNothing);
      },
    );
  }

  testWidgets('tulisan di pertanyaan rata kiri kanan dan tidak renggang', (
    tester,
  ) async {
    const texts = [
      'Transportasi Rp70.000 akan dihapus dan tidak bisa kembali.',
      'Bensin Rp465.000 akan dihapus dan tidak bisa kembali.',
      'Isian Anda belum tersimpan dan akan hilang.',
      'Makanan akan dihapus. Catatan Anda tidak berubah.',
      'Catatan lama tetap memakai nama ini. Anggaran untuk kategori ini ikut '
          'dihapus.',
      'What you entered is not saved yet and will be lost.',
    ];
    var uneven = 0;
    for (final width in [360.0, 384.0, 393.0, 411.0, 430.0]) {
      await tester.openApp(size: Size(width, 891));
      for (final text in texts) {
        final answer = confirm(
          tester.element(find.byType(Scaffold).first),
          title: 'Judul',
          body: text,
          stay: 'Batal',
          go: 'Hapus',
        );
        await tester.pumpAndSettle();
        final lines = tester.linesOf(text);
        final reason = '$width: $text';
        // Spasi biasa selebar 4 sampai 5.
        expect(lines.gap, lessThan(18), reason: reason);
        if (lines.short > 1) uneven++;
        if (width == 411) expect(lines.short, lessThan(1), reason: reason);
        await tester.tapText('Batal');
        expect(await answer, isFalse);
      }
    }
    // Hanya bila tidak ada ukuran tulisan yang pas.
    expect(uneven, lessThanOrEqualTo(2));
  });
}
