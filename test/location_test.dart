import 'package:flutter_test/flutter_test.dart';
import 'package:waktu_sholat/models/saved_location.dart';
import 'package:waktu_sholat/services/location_service.dart';

void main() {
  test('nearestCity memilih Surabaya untuk koordinat dekat Surabaya', () {
    final r = LocationService.nearestCity(-7.26, 112.75);
    expect(r.city, 'Surabaya');
    expect(r.distanceKm, lessThan(5));
  });

  test('nearestCity memilih Jakarta untuk koordinat dekat Jakarta', () {
    final r = LocationService.nearestCity(-6.2, 106.85);
    expect(r.city, 'Jakarta');
  });

  test('SavedLocation toMap dan fromMap konsisten', () {
    final loc = SavedLocation(
      label: 'Malang',
      latitude: -7.9666,
      longitude: 112.6326,
      accuracy: 12.5,
      createdAt: DateTime(2026, 12, 16, 20, 0),
    );
    final back = SavedLocation.fromMap(loc.toMap());
    expect(back.label, 'Malang');
    expect(back.latitude, -7.9666);
    expect(back.accuracy, 12.5);
    expect(back.createdAt, DateTime(2026, 12, 16, 20, 0));
  });
}
