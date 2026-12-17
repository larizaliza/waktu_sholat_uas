import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../database/database_helper.dart';
import '../models/prayer_time.dart';
import '../models/saved_location.dart';
import '../services/app_settings.dart';
import '../services/location_service.dart';
import '../services/prayer_api_service.dart';

/// Status proses pengambilan lokasi GPS.
enum _Status { idle, loading, success, error }

/// Halaman Lokasi GPS (UAS).
///
/// - Mengambil koordinat perangkat dengan GPS (device capability).
/// - Menentukan kota terdekat dari 10 kota aplikasi.
/// - Menampilkan jadwal sholat berdasarkan koordinat.
/// - Menyimpan lokasi ke SQLite dan lokasi terakhir ke Shared Preferences.
class LocationScreen extends StatefulWidget {
  final AppSettings settings;
  const LocationScreen({super.key, required this.settings});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final _locationService = LocationService();
  final _api = PrayerApiService();
  final _db = DatabaseHelper.instance;

  _Status _status = _Status.idle;
  LocationException? _error;

  double? _lat;
  double? _lng;
  double? _accuracy;
  NearestCity? _nearest;

  PrayerTime? _prayer;
  bool _prayerLoading = false;
  bool _prayerFromCache = false;
  String? _prayerError;

  List<SavedLocation> _saved = [];
  bool _savedLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  // ---------------------------------------------------------------------------
  // Proses asinkron
  // ---------------------------------------------------------------------------

  /// Membaca daftar lokasi tersimpan dari SQLite.
  Future<void> _loadSaved() async {
    try {
      final list = await _db.getLocations();
      if (!mounted) return;
      setState(() {
        _saved = list;
        _savedLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _savedLoading = false);
    }
  }

  /// Mendeteksi lokasi: loading -> berhasil / gagal.
  Future<void> _detect() async {
    setState(() {
      _status = _Status.loading;
      _error = null;
      _prayer = null;
      _prayerError = null;
      _prayerFromCache = false;
    });

    try {
      final pos = await _locationService.getCurrentPosition();
      final nearest =
          LocationService.nearestCity(pos.latitude, pos.longitude);

      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _accuracy = pos.accuracy;
        _nearest = nearest;
        _status = _Status.success;
      });

      // Simpan lokasi terakhir ke Shared Preferences.
      await widget.settings.setLastLocation(
        latitude: pos.latitude,
        longitude: pos.longitude,
        label: nearest.city,
      );

      await _loadPrayer();
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _status = _Status.error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = const LocationException(
          LocationFailure.unknown,
          'Terjadi kesalahan yang tidak terduga.',
        );
        _status = _Status.error;
      });
    }
  }

  /// Mengambil jadwal sholat untuk koordinat saat ini.
  /// Jika gagal (mis. offline), pakai jadwal kota terdekat dari SQLite.
  Future<void> _loadPrayer() async {
    final lat = _lat, lng = _lng, nearest = _nearest;
    if (lat == null || lng == null || nearest == null) return;

    setState(() {
      _prayerLoading = true;
      _prayerError = null;
    });

    final today = DateTime.now();
    try {
      final result = await _api.fetchPrayerTimesByCoordinates(
        latitude: lat,
        longitude: lng,
        date: today,
        method: widget.settings.method,
        label: nearest.city,
      );
      if (!mounted) return;
      setState(() {
        _prayer = result;
        _prayerFromCache = false;
      });
    } catch (e) {
      PrayerTime? cached;
      try {
        cached = await _db.getByCityDate(
          nearest.city,
          DateFormat('yyyy-MM-dd').format(today),
        );
      } catch (_) {
        cached = null;
      }
      if (!mounted) return;
      setState(() {
        if (cached != null) {
          _prayer = cached;
          _prayerFromCache = true;
        } else {
          _prayer = null;
          _prayerError = e.toString().replaceFirst('Exception: ', '');
        }
      });
    } finally {
      if (mounted) setState(() => _prayerLoading = false);
    }
  }

  /// Menyimpan lokasi saat ini ke SQLite.
  Future<void> _saveLocation() async {
    final lat = _lat, lng = _lng, nearest = _nearest;
    if (lat == null || lng == null || nearest == null) return;

    await _db.insertLocation(SavedLocation(
      label: nearest.city,
      latitude: lat,
      longitude: lng,
      accuracy: _accuracy ?? 0,
      createdAt: DateTime.now(),
    ));
    await _loadSaved();
    _snack('Lokasi disimpan');
  }

  Future<void> _deleteSaved(SavedLocation loc) async {
    await _db.deleteLocation(loc.id!);
    await _loadSaved();
    _snack('Lokasi ${loc.label} dihapus');
  }

  /// Menjadikan kota terdekat sebagai kota aktif (Shared Preferences).
  Future<void> _useCity(String city) async {
    await widget.settings.setCity(city);
    _snack('Kota diubah ke $city. Jadwal utama akan menyesuaikan.');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------------------
  // Tampilan
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lokasi GPS')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildIntro(),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _status == _Status.loading ? null : _detect,
            icon: const Icon(Icons.my_location_rounded),
            label: Text(
              _status == _Status.loading
                  ? 'Mencari lokasi...'
                  : 'Deteksi Lokasi Saya',
            ),
          ),
          const SizedBox(height: 16),
          _buildResult(),
          const SizedBox(height: 24),
          _buildSavedSection(),
        ],
      ),
    );
  }

  Widget _buildIntro() {
    final lat = widget.settings.lastLat;
    final lng = widget.settings.lastLng;
    final label = widget.settings.lastLabel;
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Gunakan GPS untuk menentukan kota Anda secara otomatis.',
              style: theme.textTheme.bodyMedium,
            ),
            if (lat != null && lng != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.history_rounded, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Lokasi terakhir: ${label ?? '-'} '
                      '(${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResult() {
    switch (_status) {
      case _Status.idle:
        return const SizedBox.shrink();
      case _Status.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        );
      case _Status.error:
        return _buildError();
      case _Status.success:
        return _buildSuccess();
    }
  }

  Widget _buildError() {
    final error = _error!;
    final scheme = Theme.of(context).colorScheme;

    VoidCallback action;
    bool showRetry = false;
    String actionLabel = 'Coba Lagi';
    IconData actionIcon = Icons.refresh;

    switch (error.type) {
      case LocationFailure.deniedForever:
        action = _locationService.openAppSettings;
        showRetry = true;
        actionLabel = 'Buka Pengaturan Aplikasi';
        actionIcon = Icons.settings;
        break;
      case LocationFailure.serviceDisabled:
        action = _locationService.openLocationSettings;
        showRetry = true;
        actionLabel = 'Buka Pengaturan Lokasi';
        actionIcon = Icons.location_searching;
        break;
      default:
        action = _detect;
    }

    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_off_rounded,
                    color: scheme.onErrorContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    error.message,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: action,
                  icon: Icon(actionIcon),
                  label: Text(actionLabel),
                ),
                if (showRetry)
                  TextButton(onPressed: _detect, child: const Text('Coba Lagi')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    final nearest = _nearest!;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Koordinat perangkat', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                _infoRow('Latitude', _lat!.toStringAsFixed(6)),
                _infoRow('Longitude', _lng!.toStringAsFixed(6)),
                _infoRow('Akurasi', '± ${_accuracy!.toStringAsFixed(0)} m'),
                const Divider(height: 24),
                _infoRow('Kota terdekat', nearest.city),
                _infoRow('Jarak', '${nearest.distanceKm.toStringAsFixed(1)} km'),
                if (nearest.distanceKm > 150)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Anda cukup jauh dari kota pada daftar. Jadwal di bawah '
                      'tetap dihitung dari koordinat Anda.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _useCity(nearest.city),
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text('Gunakan ${nearest.city}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _saveLocation,
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('Simpan Lokasi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildPrayerCard(),
      ],
    );
  }

  Widget _buildPrayerCard() {
    final theme = Theme.of(context);

    Widget content;
    if (_prayerLoading) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_prayer != null) {
      final p = _prayer!;
      content = Column(
        children: [
          if (_prayerFromCache)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const Icon(Icons.cloud_done_rounded, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode offline: memakai jadwal ${p.city} yang tersimpan.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          _infoRow('Subuh', p.fajr),
          _infoRow('Terbit', p.sunrise),
          _infoRow('Dzuhur', p.dhuhr),
          _infoRow('Ashar', p.asr),
          _infoRow('Maghrib', p.maghrib),
          _infoRow('Isya', p.isha),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_prayerError ?? 'Jadwal belum tersedia.'),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _loadPrayer,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Jadwal sholat di lokasi Anda',
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            content,
          ],
        ),
      ),
    );
  }

  Widget _buildSavedSection() {
    final theme = Theme.of(context);
    final fmt = DateFormat('d MMM yyyy, HH:mm', 'id_ID');

    Widget body;
    if (_savedLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_saved.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Belum ada lokasi tersimpan.'),
      );
    } else {
      body = Column(
        children: _saved
            .map(
              (loc) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.place_outlined),
                title: Text(loc.label),
                subtitle: Text(
                  '${loc.latitude.toStringAsFixed(4)}, '
                  '${loc.longitude.toStringAsFixed(4)}\n'
                  '${fmt.format(loc.createdAt)}',
                ),
                isThreeLine: true,
                onTap: () => _useCity(loc.label),
                trailing: IconButton(
                  tooltip: 'Hapus',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deleteSaved(loc),
                ),
              ),
            )
            .toList(),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Lokasi tersimpan', style: theme.textTheme.titleMedium),
        if (_saved.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Ketuk item untuk memakai kotanya.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        body,
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
