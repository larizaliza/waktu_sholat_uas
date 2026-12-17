import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../models/prayer_time.dart';

/// Layanan untuk mengambil jadwal sholat dari API Aladhan.
class PrayerApiService {
  static const _host = 'api.aladhan.com';

  /// Mengambil jadwal sholat berdasarkan nama kota secara asinkron.
  /// Mengembalikan [Future] karena proses jaringan membutuhkan waktu.
  Future<PrayerTime> fetchPrayerTimes({
    required String city,
    required DateTime date,
    required int method,
  }) async {
    final dateParam = DateFormat('dd-MM-yyyy').format(date);
    final uri = Uri.https(_host, '/v1/timingsByCity/$dateParam', {
      'city': city,
      'country': 'Indonesia',
      'method': method.toString(),
    });

    final json = await _getJson(uri);
    return PrayerTime.fromApi(
      json,
      city: city,
      date: DateFormat('yyyy-MM-dd').format(date),
    );
  }

  /// UAS: mengambil jadwal sholat berdasarkan koordinat GPS.
  /// [label] adalah nama yang dipakai pada model (mis. kota terdekat).
  Future<PrayerTime> fetchPrayerTimesByCoordinates({
    required double latitude,
    required double longitude,
    required DateTime date,
    required int method,
    required String label,
  }) async {
    final dateParam = DateFormat('dd-MM-yyyy').format(date);
    final uri = Uri.https(_host, '/v1/timings/$dateParam', {
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'method': method.toString(),
    });

    final json = await _getJson(uri);
    return PrayerTime.fromApi(
      json,
      city: label,
      date: DateFormat('yyyy-MM-dd').format(date),
    );
  }

  /// Permintaan GET bersama: timeout 10 detik dan pesan kesalahan yang ramah.
  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw HttpException('Server mengembalikan kode ${response.statusCode}');
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on TimeoutException {
      throw Exception('Koneksi timeout. Periksa jaringan internet.');
    } on SocketException {
      throw Exception('Tidak ada koneksi internet.');
    }
  }
}
