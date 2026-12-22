# VELORA

Aplikasi Android untuk mencatat keuangan pribadi: pemasukan, pengeluaran, saldo
beberapa akun, anggaran, tabungan, utang dan piutang, transaksi rutin, laporan,
dan scan struk. Semua catatan disimpan di HP dengan SQLite. Tidak perlu internet
dan tidak perlu mendaftar. Versi rilisnya bahkan tidak punya izin internet, yang
dicabut di `android/app/src/release/AndroidManifest.xml`.

## Menjalankan

```
flutter run                    # di HP atau emulator
flutter test                   # semua tes
flutter build apk --release    # hasilnya di build/app/outputs/flutter-apk
```

Setelah membuat versi rilis, scan satu struk dengan APK itu. Pembaca struk pernah
berhenti bekerja hanya di versi rilis, dan tes otomatis tidak bisa melihatnya.

## Susunan kode

Tiap fitur punya foldernya sendiri di `lib/`, berisi halaman dan perhitungannya.
Tesnya ada di `test/`.

| Folder | Isi |
| --- | --- |
| `core` | Penyimpanan, tema, tanggal, uang, dan komponen yang dipakai bersama |
| `home` | Beranda: total saldo, kartu akun, aksi cepat, tabungan, transaksi terakhir |
| `accounts` | Akun dan gambar kartunya |
| `transactions` | Pencatatan, kategori, dan riwayat |
| `scan` | Foto struk, pembacanya, dan halaman periksa struk |
| `plans` | Menu Rencana, pintu ke empat folder berikut |
| `budgets`, `savings`, `debts`, `recurring` | Anggaran, tabungan, utang piutang, transaksi rutin |
| `health` | Kesehatan keuangan |
| `reports` | Grafik, laporan, serta PDF dan CSV |
| `settings` | Setelan, kunci aplikasi, dan cadangan |

## Yang sering diubah

- **Warna dan bentuk:** `lib/core/theme.dart`. Halaman tidak menyimpan warnanya
  sendiri.
- **Tulisan:** langsung di halamannya, selalu berpasangan:
  `context.t('Simpan', 'Save')`.
- **Kartu akun di beranda:** sedang disembunyikan. Ubah `showsCardsOnHome` di
  `lib/home/card_deck.dart` menjadi `true` untuk menampilkannya lagi.
- **Kartu bank baru:** satu baris di `lib/accounts/brand.dart` dan satu gambar
  dengan nama yang sama di `assets/cards/`.
- **Tabel:** naikkan `schemaVersion` di `lib/core/schema.dart`, lalu tambahkan
  perubahannya di `upgradeTables` supaya catatan lama ikut menyesuaikan.

## Sebelum dipublikasikan

- Ganti `com.example.money_app` di `android/app/build.gradle.kts`. Setelah terbit,
  nama ini tidak bisa diubah lagi.
- Buat kunci tanda tangan sendiri. Versi rilis masih memakai kunci pengembangan.
- Gambar kartu bank di `assets/cards/` tidak ikut di repositori ini karena memuat
  logo GoPay, Bank Jago, Mandiri, SeaBank, dan BRI. Tanpa gambar itu, kartunya
  memakai warna banknya saja. Minta izin pemilik logo sebelum memakai gambar
  seperti itu di versi yang diterbitkan.
