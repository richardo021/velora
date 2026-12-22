import 'package:material_ui/material_ui.dart';

import 'phone.dart';
import 'store.dart';
import 'words.dart';

/// Memberi semua halaman akses ke catatan dan HP. Halaman yang memakainya
/// dibangun ulang setiap kali catatan berubah.
class AppScope extends InheritedNotifier<Store> {
  const AppScope({
    super.key,
    required Store store,
    required this.phone,
    required super.child,
  }) : super(notifier: store);

  final Phone phone;
}

extension AppContext on BuildContext {
  AppScope get _scope => dependOnInheritedWidgetOfExactType<AppScope>()!;

  Store get store => _scope.notifier!;

  Phone get phone => _scope.phone;

  String t(String indonesian, String english) => store.t(indonesian, english);
}
