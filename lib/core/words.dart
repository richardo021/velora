import 'dates.dart';
import 'preferences.dart';
import 'store.dart';

const _months = {
  Language.id: [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ],
  Language.en: [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ],
};

const _days = {
  Language.id: ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'],
  Language.en: [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ],
};

/// Tulisan dalam bahasa yang dipilih pengguna.
extension Words on Store {
  // shortcut: kedua bahasa ditulis berdampingan di tempat pemakaiannya, pindah
  // ke flutter gen-l10n bila perlu bahasa ketiga.
  String t(String indonesian, String english) =>
      language == Language.id ? indonesian : english;

  String monthName(DateTime day) => _months[language]![day.month - 1];

  String dayName(DateTime day) => _days[language]![day.weekday - 1];

  String monthYear(DateTime day) => '${monthName(day)} ${day.year}';

  String fullDate(DateTime day) => '${day.day} ${monthYear(day)}';

  /// Misalnya "Minggu, 20 Desember".
  String longDay(DateTime day) =>
      '${dayName(day)}, ${day.day} ${monthName(day)}';

  /// Tanggal yang singkat dan akrab, misalnya "Kemarin" atau "18 Des".
  String dayLabel(DateTime day) {
    switch (daysBetween(today, day)) {
      case 0:
        return t('Hari ini', 'Today');
      case -1:
        return t('Kemarin', 'Yesterday');
      case 1:
        return t('Besok', 'Tomorrow');
    }
    return shortDate(day);
  }

  /// Selalu tanggalnya, misalnya "21 Des", juga untuk hari ini dan kemarin.
  String shortDate(DateTime day) {
    final label = '${day.day} ${monthName(day).substring(0, 3)}';
    return day.year == today.year ? label : '$label ${day.year}';
  }

  /// [dayLabel] untuk di tengah kalimat, misalnya "kemarin" atau "18 Des".
  String dayInText(DateTime day) {
    final label = dayLabel(day);
    return label.startsWith(RegExp('[0-9]')) ? label : label.toLowerCase();
  }
}
