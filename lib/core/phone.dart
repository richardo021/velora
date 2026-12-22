import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:timezone/timezone.dart' show TZDateTime, UTC;

import '../recurring/reminders.dart';

const _tooBig = 200 << 20;

/// Yang diminta aplikasi ke HP: pemberitahuan, kunci layar, dan berkas.
class Phone {
  static const _channel = MethodChannel('finscan/phone');

  /// Folder pribadi aplikasi, tempat catatan disimpan.
  Future<String> folder() async =>
      (await _channel.invokeMethod<String>('folder'))!;

  /// Menyembunyikan isi aplikasi di daftar aplikasi yang sedang terbuka.
  Future<void> hideInRecents(bool hide) =>
      _channel.invokeMethod('hideInRecents', hide);

  late final _notifications = FlutterLocalNotificationsPlugin();
  late final _ready = _notifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_launcher_monochrome'),
    ),
  );

  AndroidFlutterLocalNotificationsPlugin get _android =>
      _notifications.resolvePlatformSpecificImplementation()!;

  Future<bool> get mayNotify async =>
      await _android.areNotificationsEnabled() ?? false;

  /// Android hanya menampilkan pertanyaannya dua kali. Setelah itu hasilnya
  /// langsung false.
  Future<bool> askToNotify() async =>
      await _android.requestNotificationsPermission() ?? false;

  Future<void> openNotificationSettings() =>
      _android.openAppNotificationSettings();

  /// [channel] adalah nama yang tampil di setelan pemberitahuan HP.
  NotificationDetails _details(String channel) => NotificationDetails(
    android: AndroidNotificationDetails(
      'pengingat',
      channel,
      importance: Importance.high,
      priority: Priority.high,
      color: const Color(0xFF155A45),
    ),
  );

  /// [id] harus negatif, karena yang positif dipakai pengingat.
  Future<void> notify(int id, String channel, String title, String body) async {
    await _ready;
    await _notifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details(channel),
    );
  }

  List<Reminder>? _reminders;

  /// Mengganti semua pengingat yang sudah dijadwalkan.
  Future<void> remind(String channel, List<Reminder> reminders) async {
    if (listEquals(reminders, _reminders)) return;
    _reminders = reminders;
    await _ready;
    await _notifications.cancelAllPendingNotifications();
    for (final (i, reminder) in reminders.indexed) {
      // Sudah ada daftar yang lebih baru.
      if (!identical(_reminders, reminders)) return;
      await _notifications.zonedSchedule(
        id: i,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: TZDateTime.from(reminder.at, UTC),
        notificationDetails: _details(channel),
        // Tidak perlu tepat sampai menitnya, jadi tidak perlu izin khusus.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  /// Ada sidik jari atau wajah yang terdaftar.
  Future<bool> get hasBiometrics async =>
      (await LocalAuthentication().getAvailableBiometrics()).isNotEmpty;

  Future<bool> get hasScreenLock => LocalAuthentication().isDeviceSupported();

  /// Meminta bukti bahwa ini pemilik HP. Selain sidik jari, kunci layar HP
  /// juga boleh dipakai kecuali [biometricOnly].
  Future<bool> authenticate({
    required String title,
    required String reason,
    required String cancel,
    required bool biometricOnly,
  }) async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: reason,
        biometricOnly: biometricOnly,
        authMessages: [
          AndroidAuthMessages(
            signInTitle: title,
            signInHint: '',
            cancelButton: cancel,
          ),
        ],
      );
    } on LocalAuthException {
      return false;
    }
  }

  /// Pengguna memilih tempatnya. False bila dibatalkan.
  Future<bool> saveFile(String name, Uint8List bytes, String type) async =>
      await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: type) !=
      null;

  /// Null bila dibatalkan.
  Future<Uint8List?> pickFile() async {
    try {
      final file = await FilePicker.pickFile();
      // Berkas sebesar ini pasti bukan cadangan, dan tidak muat di memori HP.
      if ((await file?.length() ?? 0) > _tooBig) return Uint8List(0);
      return await file?.readAsBytes();
    } finally {
      // Salinannya tidak boleh tertinggal di penyimpanan sementara.
      await FilePicker.clearTemporaryFiles();
    }
  }
}
