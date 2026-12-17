/// Model lokasi GPS yang disimpan pengguna (disimpan di SQLite).
class SavedLocation {
  final int? id;
  final String label; // kota terdekat dari daftar kota aplikasi
  final double latitude;
  final double longitude;
  final double accuracy; // akurasi dalam meter
  final DateTime createdAt;

  SavedLocation({
    this.id,
    required this.label,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.createdAt,
  });

  /// Konversi ke Map untuk disimpan ke SQLite.
  Map<String, dynamic> toMap() => {
        'id': id,
        'label': label,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'created_at': createdAt.toIso8601String(),
      };

  /// Konversi dari baris SQLite ke objek.
  factory SavedLocation.fromMap(Map<String, dynamic> m) => SavedLocation(
        id: m['id'] as int?,
        label: m['label'] as String,
        latitude: (m['latitude'] as num).toDouble(),
        longitude: (m['longitude'] as num).toDouble(),
        accuracy: (m['accuracy'] as num).toDouble(),
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}
