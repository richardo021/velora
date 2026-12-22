import 'dart:math';

enum Period { day, week, month, year }

/// Rentang hari. [end] adalah hari pertama yang tidak termasuk.
typedef Span = ({DateTime start, DateTime end});

DateTime dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

/// Bentuk tanggal di penyimpanan, misalnya "2026-12-20". [DateTime.parse]
/// membacanya kembali.
String dayKey(DateTime day) => day.toIso8601String().substring(0, 10);

/// Minggu dimulai hari Senin.
Span spanOf(Period period, DateTime day) {
  final start = switch (period) {
    Period.day => dayOf(day),
    Period.week => DateTime(day.year, day.month, day.day - day.weekday + 1),
    Period.month => DateTime(day.year, day.month),
    Period.year => DateTime(day.year),
  };
  return (start: start, end: later(period, start, 1));
}

/// [count] periode setelah [day]. Tanggal 31 menjadi hari terakhir di bulan
/// yang lebih pendek.
DateTime later(Period period, DateTime day, int count) => switch (period) {
  Period.day => DateTime(day.year, day.month, day.day + count),
  Period.week => DateTime(day.year, day.month, day.day + 7 * count),
  Period.month => _clamped(day.year, day.month + count, day.day),
  Period.year => _clamped(day.year + count, day.month, day.day),
};

DateTime _clamped(int year, int month, int day) =>
    DateTime(year, month, min(day, DateTime(year, month + 1, 0).day));

/// Dihitung dalam UTC, karena hari pergantian jam musim panas tidak 24 jam.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
