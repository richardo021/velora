import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../budgets/budget.dart';
import '../budgets/budget_words.dart';
import '../recurring/reminders.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Kabar singkat di bawah layar. [undo] membatalkan yang baru saja terjadi.
void showNews(BuildContext context, String news, {VoidCallback? undo}) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: MoneyText(news),
          duration: const Duration(seconds: 6),
          persist: false,
          action: undo == null
              ? null
              : SnackBarAction(
                  label: context.t('Batalkan', 'Undo'),
                  onPressed: undo,
                ),
        ),
      );

/// Menjalankan perubahan catatan. Bila gagal, sebabnya dijelaskan dan hasilnya
/// false.
bool tryTo(BuildContext context, VoidCallback change) {
  try {
    change();
    return true;
  } on Exception {
    showNews(
      context,
      context.t(
        'Belum tersimpan. Penyimpanan HP mungkin penuh. Hapus beberapa foto '
            'atau aplikasi, lalu coba lagi.',
        'Not saved yet. Your phone storage may be full. Delete some photos or '
            'apps, then try again.',
      ),
    );
    return false;
  }
}

/// Menyimpan berkas ke tempat yang dipilih pengguna.
Future<void> saveFile(
  BuildContext context, {
  required String name,
  required String type,
  required Uint8List bytes,
  required String news,
}) async {
  var saved = false;
  try {
    saved = await context.phone.saveFile(name, bytes, type);
  } on PlatformException {
    if (!context.mounted) return;
    showNews(
      context,
      context.t(
        'Berkas belum tersimpan. Coba pilih tempat lain.',
        'The file was not saved. Try choosing another place.',
      ),
    );
  }
  if (saved && context.mounted) showNews(context, news);
}

/// Bertanya, menghapus, lalu menutup halaman ini. [delete] mengembalikan
/// sebabnya bila belum bisa dihapus.
Future<void> askToDelete(
  BuildContext context, {
  required String title,
  required String body,
  required String news,
  required String? Function() delete,
}) async {
  final sure = await confirm(
    context,
    title: title,
    body: body,
    stay: context.t('Batal', 'Cancel'),
    go: context.t('Hapus', 'Delete'),
  );
  if (!sure || !context.mounted) return;
  String? problem;
  if (!tryTo(context, () => problem = delete())) return;
  showNews(context, problem ?? news);
  if (problem == null) Navigator.pop(context);
}

/// Halaman yang dibuka dari halaman lain. [bottom] selalu terlihat.
class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    this.children = const [],
    this.list,
    this.action,
    this.bottom,
  });

  final String title;
  final List<Widget> children;

  /// Pengganti [children] yang menggulir sendiri, dengan jarak dari tepinya.
  final Widget Function(EdgeInsets padding)? list;

  /// Tombol di kanan judulnya.
  final Widget? action;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final padding = pagePadding(context);
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
        actions: [?action],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        // Bukan ListView, karena kolom yang di luar layar juga perlu diperiksa.
        child:
            list?.call(padding.copyWith(top: 8)) ??
            SingleChildScrollView(
              padding: padding.copyWith(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
      ),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(
              child: Padding(
                // Jaraknya di atas bilah navigasi HP, bukan di dalamnya, supaya
                // tombolnya tidak menempel di tepi bawah layar.
                padding: padding.copyWith(top: 12, bottom: 16),
                child: bottom,
              ),
            ),
    );
  }
}

/// Halaman isian. Yang belum benar ditunjukkan, dan yang belum tersimpan tidak
/// hilang begitu saja. Menutup dengan true setelah disimpan.
class FormPage extends StatefulWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.values,
    required this.onSave,
    this.unsaved = false,
    this.total,
    required this.children,
  });

  final String title;

  /// Semua isian saat ini, untuk mengetahui apakah ada yang berubah.
  final Object Function() values;

  /// Menyimpan isian dan mengembalikan kabarnya. Null bila tidak jadi.
  final String? Function() onSave;

  /// Isian awalnya pun belum tersimpan, misalnya hasil scan.
  final bool unsaved;

  /// Jumlah yang selalu terlihat di samping tombol Simpan.
  final int? total;
  final List<Widget> children;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  final _form = GlobalKey<FormState>();
  late final Object _before;

  @override
  void initState() {
    super.initState();
    _before = widget.values();
  }

  void _save() {
    final wrong = _form.currentState!.validateGranularly();
    if (wrong.isNotEmpty) {
      Scrollable.ensureVisible(
        wrong.first.context,
        alignment: 0.2,
        duration: const Duration(milliseconds: 250),
      );
      return;
    }
    final store = context.store;
    String? news;
    var crossed = const <Budget>[];
    final done = tryTo(
      context,
      () => crossed = store.budgetsCrossedBy(() => news = widget.onSave()),
    );
    if (!done || news == null) return;
    final warnings = [
      for (final budget in crossed) (budget.id!, store.budgetWarning(budget)),
    ];
    for (final (id, (:title, :body)) in warnings) {
      context.phone.notify(-id, store.reminderChannel, title, body);
    }
    showNews(
      context,
      [news, for (final (_, w) in warnings) w.title].join('. '),
    );
    Navigator.pop(context, true);
  }

  Future<void> _askToLeave(bool didPop, Object? _) async {
    if (didPop) return;
    final sure = await confirm(
      context,
      title: context.t('Keluar tanpa menyimpan?', 'Leave without saving?'),
      body: context.t(
        'Isian Anda belum tersimpan dan akan hilang.',
        'What you entered is not saved yet and will be lost.',
      ),
      stay: context.t('Lanjut mengisi', 'Keep editing'),
      go: context.t('Keluar', 'Leave'),
    );
    if (sure && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !widget.unsaved && widget.values() == _before,
    onPopInvokedWithResult: _askToLeave,
    child: Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      onChanged: () => setState(() {}),
      child: SubPage(
        title: widget.title,
        bottom: _saveBar(context),
        children: widget.children,
      ),
    ),
  );

  Widget _saveBar(BuildContext context) {
    final button = FilledButton(
      onPressed: _save,
      style: FilledButton.styleFrom(minimumSize: const Size(168, 60)),
      child: Text(context.t('Simpan', 'Save')),
    );
    final total = widget.total;
    if (total == null) return button;
    final text = TextTheme.of(context);
    final label = Text(
      'Total',
      style: text.bodyMedium?.copyWith(
        color: ColorScheme.of(context).onSurfaceVariant,
      ),
    );
    final amount = FittedBox(
      fit: BoxFit.scaleDown,
      child: Money(total, style: text.titleLarge),
    );
    return isCramped(context)
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              MergeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  spacing: 16,
                  children: [
                    label,
                    Flexible(child: amount),
                  ],
                ),
              ),
              button,
            ],
          )
        : Row(
            spacing: 16,
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [label, amount],
                  ),
                ),
              ),
              button,
            ],
          );
  }
}
