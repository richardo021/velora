import '../accounts/account.dart';

/// Kemajuan sebuah tabungan menuju targetnya.
extension Goal on Account {
  int get left => target! - balance;

  bool get reached => left <= 0;

  double get progress => (balance / target!).clamp(0, 1);

  /// Yang perlu ditabung tiap bulan, mulai bulan ini, supaya tercapai sebelum
  /// [due]. Kosong bila tanpa tanggal, sudah tercapai, atau sudah lewat.
  int? neededPerMonth(DateTime today) {
    final due = this.due;
    if (due == null || reached || due.isBefore(today)) return null;
    final months = (due.year - today.year) * 12 + due.month - today.month;
    return months <= 1 ? left : (left / months).ceil();
  }
}
