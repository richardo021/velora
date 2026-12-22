import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

// Terang: zamrud, dan emas untuk peringatan. Gelap: arang dan hitam dengan
// aksen kuning. Tiap tema hanya punya satu warna utama dan satu merah;
// selebihnya warna latar dan tulisan. Semua pasangan warna tulisan
// dan latarnya punya kontras minimal 4,5:1, dan diperiksa oleh
// test/theme_test.dart.
const _light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF155A45),
  onPrimary: Colors.white,
  // Latar lembut, misalnya cahaya di atas halaman.
  primaryContainer: Color(0xFFD6F0D6),
  onPrimaryContainer: Color(0xFF0B3226),
  // Aksen untuk yang sedang terpilih dan tombol utama yang hanya bergambar.
  secondary: Color(0xFF155A45),
  onSecondary: Colors.white,
  // Pilihan yang terpilih, latar gambar kecil, dan kabar baik.
  secondaryContainer: Color(0xFFE1F1E3),
  onSecondaryContainer: Color(0xFF10231C),
  // Hampir melewati batas, dan hal yang perlu diperiksa.
  tertiary: Color(0xFF856000),
  tertiaryContainer: Color(0xFFFBF0CC),
  onTertiaryContainer: Color(0xFF4A3700),
  error: Color(0xFFB3261E),
  onError: Colors.white,
  errorContainer: Color(0xFFFCE8E6),
  onErrorContainer: Color(0xFF6E1A14),
  surface: Color(0xFFF1F8F0),
  onSurface: Color(0xFF10231C),
  onSurfaceVariant: Color(0xFF485D53),
  // Kartu, lembar isian, dan dialog.
  surfaceContainerLowest: Colors.white,
  surfaceContainerLow: Colors.white,
  surfaceContainer: Colors.white,
  surfaceContainerHigh: Colors.white,
  surfaceContainerHighest: Color(0xFFDAE7DC),
  outline: Color(0xFF6A7F75),
  outlineVariant: Color(0xFFD2E1D6),
  shadow: Color(0xFF0F3D30),
  inverseSurface: Color(0xFF0F4534),
  onInverseSurface: Color(0xFFF1F8F0),
  inversePrimary: Color(0xFF8FE0BC),
);

const _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFFD23F),
  onPrimary: Color(0xFF241C00),
  primaryContainer: Color(0xFF26241C),
  onPrimaryContainer: Color(0xFFFFF0BF),
  secondary: Color(0xFFFFD23F),
  onSecondary: Color(0xFF241C00),
  secondaryContainer: Color(0xFF2D2B24),
  onSecondaryContainer: Color(0xFFF4F4F7),
  tertiary: Color(0xFFFFAB5C),
  tertiaryContainer: Color(0xFF3A2612),
  onTertiaryContainer: Color(0xFFFFDDBD),
  error: Color(0xFFFF9A8E),
  onError: Color(0xFF4D1710),
  errorContainer: Color(0xFF4A1D1A),
  onErrorContainer: Color(0xFFFFDAD4),
  surface: Color(0xFF060607),
  onSurface: Color(0xFFF4F4F7),
  onSurfaceVariant: Color(0xFFABABB4),
  surfaceContainerLowest: Color(0xFF18181B),
  surfaceContainerLow: Color(0xFF18181B),
  surfaceContainer: Color(0xFF18181B),
  surfaceContainerHigh: Color(0xFF222226),
  surfaceContainerHighest: Color(0xFF323238),
  outline: Color(0xFF80808A),
  outlineVariant: Color(0xFF2D2D33),
  inverseSurface: Color(0xFFF4F4F7),
  onInverseSurface: Color(0xFF18181B),
  inversePrimary: Color(0xFF6F5700),
);

/// Warna yang artinya selalu sama, di luar peran bawaan [ColorScheme].
extension MoneyColors on ColorScheme {
  bool get _isLight => brightness == Brightness.light;

  /// Uang masuk dan piutang hijau, uang keluar dan utang merah. Tidak pernah
  /// hanya warnanya: selalu ada tanda atau keterangan di dekatnya.
  Color get income => _isLight ? primary : const Color(0xFF7FE0B4);
  Color get expense => error;

  /// Gradasi kartu saldo dan kartu rekening polos. Tulisan di atasnya putih.
  List<Color> get hero => _isLight
      ? const [Color(0xFF0B3B2D), Color(0xFF1B6B52)]
      : const [Color(0xFF33313D), Color(0xFF111114)];

  /// Muka kartu saldo: kain satin yang gelap dengan kilau lembut, dan benang
  /// emas. Tulisan di atasnya putih.
  ({Color deep, Color satin, Color sheen, Color gold}) get heroArt => _isLight
      ? const (
          deep: Color(0xFF04271C),
          satin: Color(0xFF0B4232),
          sheen: Color(0xFF155C46),
          gold: Color(0xFFE3C67B),
        )
      : const (
          deep: Color(0xFF0B0B0C),
          satin: Color(0xFF1B1B1E),
          sheen: Color(0xFF35353A),
          gold: Color(0xFFF0CB5B),
        );

  /// Menu bawah yang terbuka, beserta gambar di atasnya.
  Color get menuPill => _isLight ? secondaryContainer : secondary;
  Color get onMenuPill => _isLight ? primary : onSecondary;

  /// Kuning tanda peringatan. Terlalu terang untuk tulisan di atas kartu, jadi
  /// dipakai sebagai latar [onWarning].
  Color get warning => const Color(0xFFFFC928);
  Color get onWarning => const Color(0xFF2E2300);

  /// Potongan ke-[index] dari [count] di grafik lingkaran: satu warna, dari
  /// yang paling pekat untuk yang terbesar. Gambar di atasnya sewarna kartu.
  Color slice(int index, int count) => count == 1
      ? primary
      : Color.lerp(
          _isLight ? hero.first : const Color(0xFFFFF0BF),
          _isLight ? const Color(0xFF5A9A7E) : const Color(0xFFA88200),
          index / (count - 1),
        )!;
}

/// Tanda milik HP yang terbaca di atas latar seterang [background]: jam di atas,
/// dan tombol HP di bawah yang berlatar [bottom].
SystemUiOverlayStyle systemBarsOver(Brightness background, {Color? bottom}) {
  final ink = background == Brightness.light
      ? Brightness.dark
      : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: background,
    statusBarIconBrightness: ink,
    systemNavigationBarColor: bottom,
    systemNavigationBarIconBrightness: ink,
  );
}

// Lexend sudah renggang, jadi jarak antarhuruf bawaan Material dihilangkan.
final _text = const TextTheme(
  displaySmall: TextStyle(
    fontSize: 40,
    height: 1.2,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w600,
  ),
  headlineSmall: TextStyle(
    fontSize: 26,
    height: 1.25,
    fontWeight: FontWeight.w600,
  ),
  titleLarge: TextStyle(fontSize: 21, height: 1.3, fontWeight: FontWeight.w600),
  titleMedium: TextStyle(
    fontSize: 18,
    height: 1.35,
    letterSpacing: 0,
    fontWeight: FontWeight.w500,
  ),
  bodyLarge: TextStyle(fontSize: 18, height: 1.45, letterSpacing: 0),
  bodyMedium: TextStyle(fontSize: 16, height: 1.45, letterSpacing: 0),
  labelLarge: TextStyle(
    fontSize: 18,
    height: 1.25,
    letterSpacing: 0,
    fontWeight: FontWeight.w600,
  ),
).apply(fontFamily: 'Lexend');

ThemeData appTheme(Brightness brightness) {
  final colors = brightness == Brightness.light ? _light : _dark;
  final button = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(64, 60)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    ),
    textStyle: WidgetStatePropertyAll(_text.labelLarge),
    iconSize: const WidgetStatePropertyAll(26),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: .all(.circular(18))),
    ),
  );
  return ThemeData(
    colorScheme: colors,
    fontFamily: 'Lexend',
    textTheme: _text,
    appBarTheme: AppBarThemeData(
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
      titleTextStyle: _text.titleLarge?.copyWith(color: colors.onSurface),
    ),
    // Bayangan tidak terlihat di latar gelap, jadi di sana kartunya bergaris
    // tepi.
    cardTheme: CardThemeData(
      color: colors.surfaceContainerLowest,
      elevation: brightness == Brightness.light ? 3 : 0,
      shadowColor: colors.shadow.withValues(alpha: 0.35),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: const .all(.circular(24)),
        side: brightness == Brightness.light
            ? BorderSide.none
            : BorderSide(color: colors.outlineVariant),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.secondary,
      foregroundColor: colors.onSecondary,
      // Hanya bertanda tambah, jadi lebih besar dari biasanya.
      sizeConstraints: const .tightFor(width: 66, height: 66),
      iconSize: 36,
      shape: const RoundedRectangleBorder(borderRadius: .all(.circular(22))),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      space: 1,
      indent: 20,
      endIndent: 20,
    ),
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(
        side: WidgetStatePropertyAll(
          BorderSide(color: colors.primary, width: 1.5),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: button.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      // Nama kolom selalu terlihat, juga setelah diisi. Flutter mengecilkannya
      // menjadi tiga perempat, jadi ukuran aslinya dibuat lebih besar.
      floatingLabelBehavior: FloatingLabelBehavior.always,
      floatingLabelStyle: TextStyle(fontSize: 22, color: colors.onSurface),
      hintStyle: _text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
      prefixStyle: _text.titleLarge?.copyWith(
        color: colors.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
      errorStyle: _text.bodyMedium?.copyWith(color: colors.error),
      errorMaxLines: 6,
      border: const OutlineInputBorder(borderRadius: .all(.circular(16))),
      enabledBorder: OutlineInputBorder(
        borderRadius: const .all(.circular(16)),
        borderSide: BorderSide(color: colors.outline),
      ),
    ),
    dialogTheme: DialogThemeData(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titleTextStyle: _text.titleLarge?.copyWith(color: colors.onSurface),
      contentTextStyle: _text.bodyLarge?.copyWith(
        color: colors.onSurfaceVariant,
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      subHeaderForegroundColor: colors.onSurface,
      // Baris yang rapat, supaya angkanya muat di kotak tanggal.
      weekdayStyle: _text.bodyLarge?.copyWith(height: 1.1),
      dayStyle: _text.bodyLarge?.copyWith(height: 1.1),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: _text.titleMedium?.copyWith(
        color: colors.onInverseSurface,
      ),
      shape: const RoundedRectangleBorder(borderRadius: .all(.circular(18))),
    ),
  );
}
