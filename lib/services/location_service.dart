import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// Jenis kegagalan saat mengambil lokasi perangkat.
enum LocationFailure {
  serviceDisabled, // GPS / layanan lokasi mati
  denied, // izin ditolak (masih bisa diminta lagi)
  deniedForever, // izin ditolak permanen (harus lewat pengaturan)
  timeout, // GPS tidak memberi hasil tepat waktu
  unknown, // kesalahan lain
}

/// Kesalahan lokasi dengan pesan yang siap ditampilkan ke pengguna.
class LocationException implements Exception {
  final LocationFailure type;
  final String message;
  const LocationException(this.type, this.message);

  @override
  String toString() => message;
}

/// Kota terdekat dari daftar kota aplikasi beserta jaraknya.
class NearestCity {
  final String city;
  final double distanceKm;
  const NearestCity(this.city, this.distanceKm);
}

/// Layanan untuk mengakses GPS perangkat (device capability).
class LocationService {
  /// Koordinat pusat untuk 10 kota yang tersedia di aplikasi.
  static const cityCoordinates = <String, ({double lat, double lng})>{
    'Probolinggo': (lat: -7.7543, lng: 113.2159),
    'Surabaya': (lat: -7.2575, lng: 112.7521),
    'Malang': (lat: -7.9666, lng: 112.6326),
    'Jakarta': (lat: -6.2088, lng: 106.8456),
    'Bandung': (lat: -6.9175, lng: 107.6191),
    'Yogyakarta': (lat: -7.7956, lng: 110.3695),
    'Semarang': (lat: -6.9667, lng: 110.4167),
    'Denpasar': (lat: -8.6705, lng: 115.2126),
    'Medan': (lat: 3.5952, lng: 98.6722),
    'Makassar': (lat: -5.1477, lng: 119.4327),
  };

  /// Mengambil posisi perangkat secara asinkron.
  ///
  /// Urutan: cek layanan lokasi -> cek/minta izin -> ambil posisi.
  /// Setiap kegagalan dilempar sebagai [LocationException].
  Future<Position> getCurrentPosition() async {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) {
      throw const LocationException(
        LocationFailure.serviceDisabled,
        'Layanan lokasi (GPS) sedang mati. Aktifkan GPS lalu coba lagi.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationException(
        LocationFailure.denied,
        'Izin lokasi ditolak. Aplikasi membutuhkan izin lokasi untuk '
        'menentukan kota Anda.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        LocationFailure.deniedForever,
        'Izin lokasi ditolak permanen. Buka pengaturan aplikasi untuk '
        'mengaktifkannya kembali.',
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } on TimeoutException {
      throw const LocationException(
        LocationFailure.timeout,
        'Lokasi tidak ditemukan dalam 15 detik. Pindah ke area terbuka '
        'lalu coba lagi.',
      );
    } on LocationServiceDisabledException {
      throw const LocationException(
        LocationFailure.serviceDisabled,
        'Layanan lokasi (GPS) sedang mati. Aktifkan GPS lalu coba lagi.',
      );
    } catch (_) {
      throw const LocationException(
        LocationFailure.unknown,
        'Gagal mengambil lokasi perangkat.',
      );
    }
  }

  /// Mencari kota terdekat dari daftar kota aplikasi.
  static NearestCity nearestCity(double latitude, double longitude) {
    String? bestCity;
    double bestMeters = double.infinity;
    cityCoordinates.forEach((city, c) {
      final meters =
          Geolocator.distanceBetween(latitude, longitude, c.lat, c.lng);
      if (meters < bestMeters) {
        bestMeters = meters;
        bestCity = city;
      }
    });
    return NearestCity(bestCity!, bestMeters / 1000);
  }

  /// Membuka pengaturan aplikasi (untuk izin yang ditolak permanen).
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  /// Membuka pengaturan lokasi perangkat (untuk menyalakan GPS).
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
