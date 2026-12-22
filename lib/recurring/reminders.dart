import '../core/money.dart';
import '../core/store.dart';
import '../core/words.dart';
import '../debts/debt.dart';
import 'recurring.dart';

typedef Reminder = ({DateTime at, String title, String body});

const _hour = 9;

/// Jadwal berikutnya tetap diingatkan walau aplikasi lama tidak dibuka.
const _ahead = 3;

extension Reminders on Store {
  /// Nama yang tampil di setelan pemberitahuan HP.
  String get reminderChannel => t('Pengingat', 'Reminders');

  /// Pemberitahuan yang perlu dijadwalkan di HP, menurut catatan sekarang.
  List<Reminder> get reminders {
    Reminder reminder(DateTime day, String title, String body) => (
      at: DateTime(day.year, day.month, day.day, _hour),
      title: title,
      body: body,
    );
    return [
      for (final r in recurring)
        for (var i = 0; i < _ahead; i++)
          reminder(
            r.occurrence(i),
            r.income
                ? t('${r.name} masuk hari ini?', 'Did ${r.name} arrive today?')
                : t('Waktunya bayar ${r.name}', 'Time to pay ${r.name}'),
            t(
              '${rupiah(r.amount)}. Tekan untuk mencatat.',
              '${rupiah(r.amount)}. Tap to record it.',
            ),
          ),
      for (final debt in debts)
        if (debt.due case final due? when !debt.settled)
          reminder(
            due,
            debt.lent
                ? t(
                    '${debt.person} berjanji membayar hari ini',
                    '${debt.person} promised to pay today',
                  )
                : t(
                    'Hari ini batas bayar utang ke ${debt.person}',
                    'Your debt to ${debt.person} is due today',
                  ),
            t('Sisanya ${rupiah(debt.left)}.', '${rupiah(debt.left)} left.'),
          ),
    ].where((r) => r.at.isAfter(now())).toList();
  }
}
