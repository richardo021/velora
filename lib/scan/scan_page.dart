import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/form_page.dart';
import '../core/widgets.dart';
import '../transactions/transaction_page.dart';
import 'receipt_page.dart';
import 'receipt_parser.dart';
import 'scanner.dart';

enum _Problem { unreadable, camera, gallery }

/// Mengambil foto struk dan membacanya.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key, this.photo});

  /// Foto yang sudah diambil tetapi belum sempat dibaca.
  final String? photo;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool _picking = false;
  String? _reading;
  _Problem? _problem;

  @override
  void initState() {
    super.initState();
    if (widget.photo case final photo?) _read(photo);
  }

  Future<void> _pick(ImageSource source) async {
    // Kamera butuh waktu untuk terbuka, jadi ketukan berikutnya diabaikan.
    if (_picking) return;
    _picking = true;
    setState(() => _problem = null);
    try {
      final photo = await ImagePicker().pickImage(source: source);
      if (photo != null && mounted) await _read(photo.path);
    } on PlatformException {
      if (!mounted) return;
      setState(
        () => _problem = source == ImageSource.camera
            ? _Problem.camera
            : _Problem.gallery,
      );
    } finally {
      _picking = false;
    }
  }

  Future<void> _read(String path) async {
    setState(() => _reading = path);
    ScanResult? result;
    try {
      result = await readReceipt(path);
    } on PlatformException {
      // Foto yang rusak diperlakukan sama dengan foto yang tidak terbaca.
    }
    if (!mounted) return;
    setState(() {
      _reading = null;
      _problem = result == null ? _Problem.unreadable : null;
    });
    if (result != null) {
      await _record(
        ReceiptPage(
          receipt: result.receipt,
          photo: path,
          dateFound: result.dateFound,
          totalFound: result.totalFound,
        ),
      );
    }
    try {
      // Ini salinan sementara. Foto asli di galeri tidak disentuh.
      File(path).deleteSync();
    } on FileSystemException {
      // Android membersihkannya sendiri saat penyimpanan menipis.
    }
  }

  /// Setelah tersimpan, halaman ini tidak diperlukan lagi.
  Future<void> _record(Widget page) async {
    final saved = await push<bool>(context, page);
    if (saved == true && mounted) Navigator.pop(context);
  }

  Widget _explain(_Problem problem) {
    final (title, body) = switch (problem) {
      _Problem.unreadable => (
        context.t('Struk belum terbaca', 'Could not read the receipt'),
        context.t(
          'Tulisan di foto kurang jelas. Coba foto lagi di tempat yang '
              'terang, dengan seluruh struk terlihat.',
          'The text in the photo is not clear. Try again in a bright place, '
              'with the whole receipt in view.',
        ),
      ),
      _Problem.camera => (
        context.t('Kamera tidak bisa dibuka', 'Could not open the camera'),
        context.t(
          'Tutup aplikasi lain yang memakai kamera, lalu coba lagi. Anda '
              'juga bisa memilih foto dari galeri.',
          'Close other apps that use the camera, then try again. You can '
              'also choose a photo from your gallery.',
        ),
      ),
      _Problem.gallery => (
        context.t('Foto tidak bisa dibuka', 'Could not open the photo'),
        context.t(
          'Coba pilih foto lain, atau ambil foto baru dengan kamera.',
          'Try another photo, or take a new one with the camera.',
        ),
      ),
    };
    return Message(mood: Mood.problem, title: title, body: body);
  }

  @override
  Widget build(BuildContext context) {
    if (_reading case final path?) return Scaffold(body: _Reading(path: path));
    final text = TextTheme.of(context);
    return SubPage(
      // Kembali ke atas saat ada masalah, supaya pesannya pasti terlihat.
      key: ValueKey(_problem),
      title: context.t('Scan struk', 'Scan receipt'),
      children: [
        if (_problem case final problem?)
          _explain(problem)
        else ...[
          Text(
            context.t(
              'Foto struk belanja Anda. Isinya dicatat otomatis.',
              'Take a photo of your receipt. It is filled in for you.',
            ),
            style: text.bodyLarge,
          ),
          const SizedBox(height: 28),
          const Center(child: ReceiptArt()),
        ],
        const SizedBox(height: 28),
        FilledButton.icon(
          onPressed: () => _pick(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(context.t('Ambil foto', 'Take a photo')),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _pick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(context.t('Pilih dari galeri', 'Choose from gallery')),
        ),
        if (_problem != null) ...[
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => _record(const TransactionPage()),
            icon: const Icon(Icons.edit_outlined),
            label: Text(context.t('Catat tanpa foto', 'Add without a photo')),
          ),
        ],
        Heading(context.t('Supaya mudah terbaca', 'For the best result')),
        for (final (icon, tip) in [
          (
            Icons.wb_sunny_outlined,
            context.t('Cari tempat yang terang', 'Find a bright place'),
          ),
          (
            Icons.crop_free,
            context.t(
              'Pastikan seluruh struk terlihat',
              'Keep the whole receipt in view',
            ),
          ),
          (
            Icons.receipt_long_outlined,
            context.t(
              'Ratakan struk yang terlipat',
              'Flatten a folded receipt',
            ),
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Row(
              spacing: 14,
              children: [
                Icon(icon, color: ColorScheme.of(context).primary),
                Expanded(child: Text(tip, style: text.bodyLarge)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: SingleChildScrollView(
        padding: pagePadding(context),
        child: Column(
          spacing: 20,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.file(
                File(path),
                height: MediaQuery.sizeOf(context).height * 0.4,
                // Foto kamera sangat besar, sedangkan di sini tampil kecil.
                cacheHeight: 1200,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                context.t('Sedang membaca struk…', 'Reading your receipt…'),
                style: TextTheme.of(context).titleLarge,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(
              width: 220,
              child: LinearProgressIndicator(
                minHeight: 6,
                borderRadius: BorderRadius.all(Radius.circular(3)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
