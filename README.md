# Waktu Sholat

Aplikasi mobile berbasis Flutter untuk menampilkan jadwal sholat harian, lengkap dengan
deteksi lokasi otomatis menggunakan GPS. Dibuat sebagai tugas UTS dan dikembangkan untuk UAS
mata kuliah Pemrograman Multiplatform.

📝 Nama: ALZAINAP LARIZA K | NIM: 240605110055 | Kelas: A

## Deskripsi Singkat

Waktu Sholat menampilkan jadwal sholat harian (Subuh, Terbit, Dzuhur, Ashar, Maghrib, dan Isya)
yang diambil dari API Aladhan, lengkap dengan hitung mundur menuju sholat berikutnya. Jadwal yang
berhasil dimuat disimpan di perangkat sehingga tetap dapat dibuka tanpa internet. Pada UAS ditambahkan
fitur **Lokasi GPS** agar kota dan jadwal dapat ditentukan otomatis dari posisi pengguna.

## Fitur Utama (UTS)

- Jadwal sholat harian berdasarkan kota
- Sholat berikutnya dengan hitung mundur
- Pilihan 10 kota dan 3 metode perhitungan (Kemenag RI, Muslim World League, Egyptian General Authority)
- Jadwal tersimpan otomatis (SQLite) dan dapat dihapus satu per satu atau semuanya
- Mode offline saat tidak ada koneksi internet
- Mode gelap
- Pengaturan tersimpan setelah aplikasi ditutup (Shared Preferences)

## Fitur Tambahan pada UAS: Lokasi GPS

Halaman baru `LocationScreen`, dibuka dari tombol **Lokasi GPS** di halaman utama.

- Deteksi koordinat perangkat (latitude, longitude, dan akurasi) memakai GPS
- Penentuan kota terdekat dari 10 kota pada aplikasi, beserta jaraknya
- Jadwal sholat berdasarkan koordinat pengguna (endpoint Aladhan `timings`)
- Tombol **Gunakan [kota]** untuk menjadikan kota hasil deteksi sebagai kota aktif
- Simpan, lihat, dan hapus lokasi (SQLite), serta menampilkan lokasi terakhir (Shared Preferences)
- Penanganan kondisi gagal: GPS mati, izin ditolak, izin ditolak permanen, timeout, dan tidak ada internet
  (jadwal kota terdekat dari SQLite dipakai sebagai cadangan)

## Teknologi dan Package

- Flutter dan Dart
- `http` untuk mengambil data dari API Aladhan
- `shared_preferences` untuk menyimpan pengaturan dan lokasi terakhir
- `sqflite` dan `path` untuk database SQLite
- `intl` untuk format tanggal
- `geolocator` untuk mengakses GPS dan izin lokasi (UAS)

## Penerapan Konsep

- Asynchronous programming: `Future`, `async`, `await` untuk GPS, API, database, dan pengaturan
- Data persistence: Shared Preferences (pengaturan dan lokasi terakhir) dan SQLite
  (jadwal dan lokasi tersimpan, database versi 2 dengan migrasi)
- Device capabilities: GPS dan runtime permission lokasi
- Navigasi: `Navigator.push` dari halaman utama ke halaman Lokasi GPS

## Cara Menjalankan

1. Pasang Flutter SDK dan pastikan `flutter doctor` tidak ada masalah pada bagian Android.
2. Clone repositori:
   `git clone https://github.com/larizaliza/waktu_sholat_uas.git`
3. Masuk ke folder project: `cd waktu_sholat_uas`
4. Pasang dependensi: `flutter pub get`
5. Sambungkan perangkat Android (USB debugging aktif) atau nyalakan emulator, lalu jalankan:
   `flutter run`

Catatan:
- Aplikasi membutuhkan koneksi internet saat pertama kali memuat jadwal.
- Untuk fitur Lokasi GPS, aktifkan GPS dan izinkan akses lokasi saat diminta.
  Di emulator, atur lokasi lewat Extended controls > Location.

## Struktur Folder

- `lib/database/` pengelolaan SQLite
- `lib/models/` model data (jadwal sholat dan lokasi tersimpan)
- `lib/screens/` halaman aplikasi (utama, jadwal tersimpan, pengaturan, lokasi GPS)
- `lib/services/` layanan API, pengaturan, dan lokasi GPS
- `lib/main.dart` titik awal aplikasi
- `test/` pengujian otomatis
