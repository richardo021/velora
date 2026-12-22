import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/form_page.dart';
import '../core/widgets.dart';
import 'backup.dart';

/// Menyimpan salinan semua catatan, dan mengembalikannya.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  BackupProblem? _problem;

  /// Sampai jendela berkas HP tertutup. Yang kedua akan ditolak Android.
  bool _busy = false;

  Future<void> _once(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backup() async {
    final store = context.store;
    late final Uint8List bytes;
    if (!tryTo(context, () => bytes = store.backup())) return;
    await saveFile(
      context,
      name: 'velora-${dayKey(store.today)}.db',
      type: 'application/octet-stream',
      bytes: bytes,
      news: context.t('Cadangan tersimpan', 'Backup saved'),
    );
  }

  Future<void> _restore() async {
    final store = context.store;
    setState(() => _problem = null);
    Uint8List? bytes;
    try {
      bytes = await context.phone.pickFile();
      if (bytes == null) return;
    } on Exception {
      // Berkas yang tidak bisa dibuka diperlakukan sama dengan yang rusak.
      bytes = Uint8List(0);
    }
    if (!mounted) return;
    final sure = await confirm(
      context,
      title: context.t('Ganti semua catatan?', 'Replace all records?'),
      body: context.t(
        'Semua catatan di aplikasi ini diganti dengan isi cadangan. Yang '
            'belum dicadangkan akan hilang.',
        'All records in this app are replaced by the backup. Anything not '
            'backed up will be lost.',
      ),
      stay: context.t('Batal', 'Cancel'),
      go: context.t('Ganti', 'Replace'),
    );
    if (!sure || !mounted) return;
    BackupProblem? problem;
    if (!tryTo(context, () => problem = store.restore(bytes!))) return;
    setState(() => _problem = problem);
    if (problem == null) {
      showNews(
        context,
        context.t('Catatan sudah dipulihkan', 'Records restored'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    return SubPage(
      // Kembali ke atas saat ada masalah, supaya pesannya pasti terlihat.
      key: ValueKey(_problem),
      title: context.t('Cadangan', 'Backup'),
      children: [
        if (_problem case final problem?) ...[
          Message(
            mood: Mood.problem,
            title: context.t(
              'Cadangan tidak bisa dipakai',
              'This backup cannot be used',
            ),
            body: switch (problem) {
              BackupProblem.notBackup => context.t(
                'Berkas itu bukan cadangan VELORA, atau isinya rusak. '
                    'Catatan Anda tidak berubah.',
                'That file is not a VELORA backup, or it is damaged. Your '
                    'records have not changed.',
              ),
              BackupProblem.newer => context.t(
                'Cadangan itu dibuat oleh aplikasi yang lebih baru. Perbarui '
                    'dulu aplikasi ini. Catatan Anda tidak berubah.',
                'That backup was made by a newer app. Update this app first. '
                    'Your records have not changed.',
              ),
            },
          ),
          const SizedBox(height: 20),
        ],
        Text(
          context.t(
            'Cadangan adalah salinan semua catatan Anda dalam satu berkas. '
                'Simpan di tempat lain, misalnya Google Drive, supaya catatan '
                'tidak hilang bila HP rusak atau diganti.',
            'A backup is a copy of all your records in one file. Keep it '
                'somewhere else, such as Google Drive, so nothing is lost if '
                'your phone breaks or is replaced.',
          ),
          style: text.bodyLarge,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : () => _once(_backup),
          icon: const Icon(Icons.save_alt),
          label: Text(context.t('Buat cadangan', 'Make a backup')),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _once(_restore),
          icon: const Icon(Icons.restore),
          label: Text(context.t('Pulihkan dari cadangan', 'Restore a backup')),
        ),
        const SizedBox(height: 24),
        Text(
          context.t(
            'Siapa pun yang memegang berkasnya bisa membaca catatan Anda. PIN '
                'tidak ikut dicadangkan.',
            'Anyone who has the file can read your records. Your PIN is not '
                'included.',
          ),
          style: text.bodyLarge,
        ),
      ],
    );
  }
}
