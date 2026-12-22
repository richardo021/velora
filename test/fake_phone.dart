import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/core/phone.dart';
import 'package:money_app/recurring/reminders.dart';

/// Satu baris tulisan seperti yang dikirim pembaca teks Android.
Map<String, Object> textLine(String text, double left, double top) => {
  'text': text,
  'rect': {'left': left, 'top': top, 'right': left + 100, 'bottom': top + 20},
  'recognizedLanguages': <String>[],
  'points': [
    for (final (x, y) in [(0, 0), (100, 0), (100, 20), (0, 20)])
      {'x': (left + x).round(), 'y': (top + y).round()},
  ],
  'elements': <Object>[],
  'confidence': 0.9,
  'angle': 0.0,
};

Map<String, Object> textBlock(List<Map<String, Object>> lines) => {
  ...textLine('', 0, 0),
  'lines': lines,
};

/// HP tiruan: kamera, galeri, pembaca teks, pemberitahuan, kunci layar, dan
/// berkas.
class FakePhone implements Phone {
  FakePhone() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('google_mlkit_text_recognizer'),
      (call) async {
        readerCalls.add(call.method);
        if (call.method != 'vision#startTextRecognizer') return null;
        if (readerBroken) throw PlatformException(code: 'gagal');
        return {'text': '', 'blocks': blocks};
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/image_picker'),
      (call) async {
        if (call.method == 'retrieve') {
          return lostPhoto == null
              ? null
              : {'type': 'image', 'path': lostPhoto};
        }
        pickerCalls++;
        if (pickerDelay case final delay?) await Future<void>.delayed(delay);
        if (cameraBroken) throw PlatformException(code: 'no_available_camera');
        return photo;
      },
    );
  }

  final readerCalls = <String>[];
  List<Map<String, Object>> blocks = [];
  bool readerBroken = false;

  String? photo;

  /// Foto yang sudah diambil saat Android menutup aplikasi di latar belakang.
  String? lostPhoto;
  bool cameraBroken = false;
  int pickerCalls = 0;
  Duration? pickerDelay;

  set printed(String receipt) => blocks = [
    textBlock([
      for (final (i, row) in receipt.trim().split('\n').indexed)
        textLine(row.trim(), 20, i * 40),
    ]),
  ];

  bool allowsNotifications = true;

  /// Jawaban pengguna saat dimintai izin pemberitahuan.
  bool grantsNotifications = true;
  bool openedNotificationSettings = false;
  final notifications = <(String title, String body)>[];
  List<Reminder> reminders = [];

  bool hidden = false;
  bool fingerprint = false;
  bool screenLock = true;

  /// Apakah pemilik HP berhasil membuktikan dirinya.
  bool isOwner = true;
  final unlocks = <({bool biometricOnly})>[];

  /// Folder pribadi aplikasi.
  late String home;

  final files = <String, Uint8List>{};
  bool savingCancelled = false;
  bool filesBroken = false;
  Uint8List? picked;

  /// Berapa kali jendela berkas HP dibuka, dan berapa lama terbukanya.
  int filesOpened = 0;
  Duration? filesDelay;

  @override
  Future<String> folder() async => home;

  @override
  Future<void> hideInRecents(bool hide) async => hidden = hide;

  @override
  Future<bool> get mayNotify async => allowsNotifications;

  @override
  Future<bool> askToNotify() async => allowsNotifications = grantsNotifications;

  @override
  Future<void> openNotificationSettings() async =>
      openedNotificationSettings = true;

  @override
  Future<void> notify(int id, String channel, String title, String body) async {
    expect(id, isNegative, reason: 'yang positif dipakai pengingat');
    notifications.add((title, body));
  }

  @override
  Future<void> remind(String channel, List<Reminder> reminders) async =>
      this.reminders = reminders;

  @override
  Future<bool> get hasBiometrics async => fingerprint;

  @override
  Future<bool> get hasScreenLock async => screenLock;

  @override
  Future<bool> authenticate({
    required String title,
    required String reason,
    required String cancel,
    required bool biometricOnly,
  }) async {
    unlocks.add((biometricOnly: biometricOnly));
    return isOwner;
  }

  @override
  Future<bool> saveFile(String name, Uint8List bytes, String type) async {
    await _openFiles();
    if (savingCancelled) return false;
    files[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> pickFile() async {
    await _openFiles();
    return picked;
  }

  Future<void> _openFiles() async {
    filesOpened++;
    if (filesDelay case final delay?) await Future<void>.delayed(delay);
    if (filesBroken) throw PlatformException(code: 'gagal');
  }
}
