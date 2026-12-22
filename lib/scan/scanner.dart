import 'dart:math';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'receipt_parser.dart';

/// Membaca foto struk di HP ini. Hasilnya null bila tidak ada isi struk yang
/// terbaca.
Future<ScanResult?> readReceipt(String path) async {
  final recognizer = TextRecognizer();
  try {
    final text = await recognizer.processImage(InputImage.fromFilePath(path));
    final lines = [for (final block in text.blocks) ...block.lines];
    if (lines.isEmpty) return null;
    final tilts = [for (final line in lines) line.angle ?? 0.0]..sort();
    return parseReceipt(
      joinRows([
        for (final line in lines)
          // Titik sudut dipakai, bukan kotaknya, karena kotak tulisan yang
          // miring lebih besar daripada tulisannya.
          if (line.cornerPoints case [
            final topLeft,
            final topRight,
            final bottomRight,
            final bottomLeft,
          ])
            (
              text: line.text,
              start: _middle(topLeft, bottomLeft),
              end: _middle(topRight, bottomRight),
              height: topLeft.distanceTo(bottomLeft),
            ),
      ], degrees: tilts[tilts.length ~/ 2]),
      DateTime.now(),
    );
  } finally {
    await recognizer.close();
  }
}

Point<double> _middle(Point<int> a, Point<int> b) =>
    Point((a.x + b.x) / 2, (a.y + b.y) / 2);
