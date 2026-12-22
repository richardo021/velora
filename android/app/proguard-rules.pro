# Pembaca teks hanya memakai huruf Latin. Modul huruf lain memang tidak ikut
# dipasang, jadi ketiadaannya bukan kesalahan.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Pembaca teks memanggil konstruktor ini lewat nama kelasnya. Aturan bawaannya
# tidak menyebut konstruktor, sehingga tanpa baris ini konstruktornya terbuang
# dan di versi rilis tidak ada struk yang bisa dibaca.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
