import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/core/dates.dart';

void main() {
  DateTime d(int year, int month, int day) => DateTime(year, month, day);

  test('tanggal disimpan sebagai teks yang urut dan terbaca lagi', () {
    expect(dayKey(d(2026, 2, 3)), '2026-02-03');
    expect(DateTime.parse(dayKey(d(2026, 2, 3))), d(2026, 2, 3));
  });

  test('minggu dimulai hari Senin, juga saat melewati pergantian tahun', () {
    expect(spanOf(Period.week, d(2026, 12, 20)), (
      start: d(2026, 12, 14),
      end: d(2026, 12, 21),
    ));
    expect(spanOf(Period.week, d(2027, 1, 1)).start, d(2026, 12, 28));
  });

  test('hari, bulan, dan tahun mencakup seluruh periodenya', () {
    expect(spanOf(Period.day, DateTime(2026, 12, 31, 23)), (
      start: d(2026, 12, 31),
      end: d(2027, 1, 1),
    ));
    expect(spanOf(Period.month, d(2026, 12, 20)), (
      start: d(2026, 12, 1),
      end: d(2027, 1, 1),
    ));
    expect(spanOf(Period.year, d(2026, 12, 20)), (
      start: d(2026, 1, 1),
      end: d(2027, 1, 1),
    ));
  });

  test('tanggal 31 jatuh di akhir bulan yang lebih pendek', () {
    final start = d(2026, 1, 31);
    expect(later(Period.month, start, 1), d(2026, 2, 28));
    expect(later(Period.month, start, 2), d(2026, 3, 31));
    expect(later(Period.month, start, 13), d(2027, 2, 28));
    expect(later(Period.year, d(2028, 2, 29), 1), d(2029, 2, 28));
  });

  test('periode sebelumnya dihitung dengan cara yang sama', () {
    expect(later(Period.month, d(2026, 3, 31), -1), d(2026, 2, 28));
    expect(later(Period.week, d(2026, 1, 5), -1), d(2025, 12, 29));
  });

  test('selisih hari tidak terpengaruh jam', () {
    expect(daysBetween(DateTime(2026, 12, 20, 23), d(2026, 12, 21)), 1);
    expect(daysBetween(d(2026, 12, 20), d(2026, 12, 18)), -2);
  });
}
