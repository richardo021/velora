import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/preferences.dart';
import '../core/store.dart';
import '../core/words.dart';
import '../transactions/category.dart';
import '../transactions/labels.dart';
import '../transactions/transaction.dart';
import 'report.dart';

extension Export on Store {
  /// Semua transaksi di [span] untuk dibuka di Excel atau Google Sheets.
  String csv(Span span) {
    final labels = Labels(this);
    // Excel berbahasa Indonesia memakai koma untuk desimal, jadi kolomnya
    // dipisah titik koma.
    final separator = language == Language.id ? ';' : ',';
    String name(int? account) => account == null ? '' : labels.account(account);
    final rows = [
      [
        t('Tanggal', 'Date'),
        t('Jenis', 'Type'),
        t('Kategori', 'Category'),
        t('Keterangan', 'Note'),
        t('Dari akun', 'From account'),
        t('Ke akun', 'To account'),
        t('Cara bayar', 'Payment method'),
        t('Jumlah', 'Amount'),
        t('Barang', 'Items'),
      ],
      for (final row in transactions(span).reversed)
        [
          dayKey(row.date),
          labels.kind(row),
          if (row.categoryId != null) labels.category(row) else '',
          if (row.kind == Kind.debt) labels.debt(row).person else row.note,
          name(row.fromId),
          name(row.toId),
          if (row.categoryId != null) methodName(row.method) else '',
          '${row.amount}',
          [
            for (final item in items(row.id!))
              '${formatQty(item.qty)} × ${item.name}',
          ].join(', '),
        ],
    ];
    // Tanda di awal memberi tahu Excel bahwa isinya UTF-8.
    return '\uFEFF${[for (final row in rows) row.map(_cell).join(separator)].join('\r\n')}\r\n';
  }

  /// Laporan siap cetak. [font] adalah berkas huruf aplikasi.
  Future<Uint8List> pdf(Span span, ByteData font) {
    final labels = Labels(this);
    final (:income, :expense) = totals(span);
    final lastDay = later(Period.day, span.end, -1);
    // Laporan setahun butuh beberapa detik, jadi tidak boleh menahan layar.
    return compute(_draw, (
      font: font,
      title: t('Laporan keuangan', 'Money report'),
      dates: lastDay == span.start
          ? fullDate(lastDay)
          : '${fullDate(span.start)} – ${fullDate(lastDay)}',
      page: t('Halaman', 'Page'),
      of: t('dari', 'of'),
      tables: [
        (
          name: t('Ringkasan', 'Summary'),
          head: null,
          rows: [
            [t('Pemasukan', 'Income'), rupiah(income)],
            [t('Pengeluaran', 'Expenses'), rupiah(expense)],
            [t('Selisih', 'Difference'), rupiah(income - expense)],
          ],
        ),
        if (expense > 0)
          (
            name: t('Pengeluaran per kategori', 'Expenses by category'),
            head: null,
            rows: [
              for (final (:category, :amount) in expensesByCategory(span))
                [_printable(categoryName(category)), rupiah(amount)],
            ],
          ),
        (
          name: t('Semua transaksi', 'All transactions'),
          head: [
            t('Tanggal', 'Date'),
            t('Transaksi', 'Transaction'),
            t('Rincian', 'Details'),
            t('Jumlah', 'Amount'),
          ],
          rows: [
            for (final row in transactions(span).reversed)
              [
                '${row.date.day} ${monthName(row.date).substring(0, 3)}',
                _printable(labels.title(row)),
                _printable(labels.details(row)),
                if (row.kind == Kind.expense)
                  rupiah(-row.amount)
                else
                  rupiah(row.amount),
              ],
          ],
        ),
      ],
    ));
  }
}

/// Isi laporan yang tinggal digambar, tanpa hubungan dengan penyimpanan.
typedef _Paper = ({
  ByteData font,
  String title,
  String dates,
  String page,
  String of,
  List<({String name, List<String>? head, List<List<String>> rows})> tables,
});

Future<Uint8List> _draw(_Paper paper) {
  final green = PdfColor.fromInt(0xFF155A45);
  final line = BorderSide(color: PdfColor.fromInt(0xFFDBE2EB));
  const wide = FlexColumnWidth(3), narrow = FlexColumnWidth(2);

  Widget table(List<String>? head, List<List<String>> rows) {
    final widths = head == null
        ? const {0: wide, 1: narrow}
        : const {0: FlexColumnWidth(1.2), 1: wide, 2: wide, 3: narrow};
    return TableHelper.fromTextArray(
      headers: head,
      headerCount: head == null ? 0 : 1,
      data: rows,
      columnWidths: widths,
      border: TableBorder(horizontalInside: line, bottom: line),
      headerAlignment: Alignment.centerLeft,
      headerStyle: const TextStyle(fontSize: 10, color: PdfColors.white),
      headerDecoration: BoxDecoration(color: green),
      cellStyle: const TextStyle(fontSize: 10),
      cellPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      // Uang selalu di kolom terakhir.
      cellAlignments: {widths.length - 1: Alignment.centerRight},
      headerAlignments: {widths.length - 1: Alignment.centerRight},
    );
  }

  final font = Font.ttf(paper.font);
  final document = Document(
    theme: ThemeData.withFont(base: font, bold: font),
    title: paper.title,
  );
  document.addPage(
    MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const EdgeInsets.all(40),
      maxPages: 100000,
      footer: (context) => Align(
        alignment: Alignment.centerRight,
        child: Text(
          '${paper.page} ${context.pageNumber} ${paper.of} '
          '${context.pagesCount}',
          style: const TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
      ),
      build: (context) => [
        Text(paper.title, style: TextStyle(fontSize: 24, color: green)),
        SizedBox(height: 4),
        Text(paper.dates),
        for (final (:name, :head, :rows) in paper.tables) ...[
          Padding(
            padding: const EdgeInsets.only(top: 22, bottom: 8),
            child: Text(name, style: const TextStyle(fontSize: 15)),
          ),
          table(head, rows),
        ],
      ],
    ),
  );
  return document.save();
}

/// Tulisan yang berawalan tanda hitung dianggap rumus oleh Excel, jadi diberi
/// tanda petik di depannya.
String _cell(String text) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final safe = line.startsWith(RegExp('[=+@-]')) ? "'$line" : line;
  return '"${safe.replaceAll('"', '""')}"';
}

/// Huruf aplikasi tidak memuat emoji dan aksara selain Latin.
String _printable(String text) =>
    text.replaceAll(RegExp(r'[^\u0020-\u024F\u1E00-\u20BF]+'), '?');
