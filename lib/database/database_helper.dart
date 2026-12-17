import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/prayer_time.dart';
import '../models/saved_location.dart';

/// Pengelola database SQLite untuk cache jadwal sholat dan lokasi GPS tersimpan.
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _table = 'prayer_times';
  static const _locTable = 'saved_locations';
  Database? _db;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'waktu_sholat.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await _createPrayerTable(db);
        await _createLocationTable(db);
      },
      // Migrasi dari versi UTS (v1): tambah tabel lokasi tanpa menghapus jadwal.
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createLocationTable(db);
        }
      },
    );
  }

  Future<void> _createPrayerTable(Database db) async {
    await db.execute('''
      CREATE TABLE $_table (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        city TEXT NOT NULL,
        date TEXT NOT NULL,
        fajr TEXT NOT NULL,
        sunrise TEXT NOT NULL,
        dhuhr TEXT NOT NULL,
        asr TEXT NOT NULL,
        maghrib TEXT NOT NULL,
        isha TEXT NOT NULL,
        fetched_at TEXT NOT NULL,
        UNIQUE(city, date)
      )
    ''');
  }

  Future<void> _createLocationTable(Database db) async {
    await db.execute('''
      CREATE TABLE $_locTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        label TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        accuracy REAL NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// CREATE / UPDATE: simpan jadwal, timpa jika kota dan tanggal sama.
  Future<void> upsert(PrayerTime p) async {
    final db = await database;
    final map = p.toMap()..remove('id');
    await db.insert(_table, map, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// READ: ambil jadwal berdasarkan kota dan tanggal.
  Future<PrayerTime?> getByCityDate(String city, String date) async {
    final db = await database;
    final rows = await db.query(
      _table,
      where: 'city = ? AND date = ?',
      whereArgs: [city, date],
      limit: 1,
    );
    return rows.isEmpty ? null : PrayerTime.fromMap(rows.first);
  }

  /// READ: ambil seluruh jadwal tersimpan (terbaru lebih dulu).
  Future<List<PrayerTime>> getAll() async {
    final db = await database;
    final rows = await db.query(_table, orderBy: 'date DESC, city ASC');
    return rows.map(PrayerTime.fromMap).toList();
  }

  /// DELETE: hapus satu jadwal.
  Future<void> delete(int id) async {
    final db = await database;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  /// DELETE: hapus semua jadwal tersimpan.
  Future<void> deleteAll() async {
    final db = await database;
    await db.delete(_table);
  }

  // ---------------------------------------------------------------------------
  // UAS: lokasi GPS tersimpan
  // ---------------------------------------------------------------------------

  /// CREATE: simpan satu lokasi GPS. Mengembalikan id baris baru.
  Future<int> insertLocation(SavedLocation loc) async {
    final db = await database;
    final map = loc.toMap()..remove('id');
    return db.insert(_locTable, map);
  }

  /// READ: ambil seluruh lokasi tersimpan (terbaru lebih dulu).
  Future<List<SavedLocation>> getLocations() async {
    final db = await database;
    final rows = await db.query(_locTable, orderBy: 'created_at DESC');
    return rows.map(SavedLocation.fromMap).toList();
  }

  /// DELETE: hapus satu lokasi tersimpan.
  Future<void> deleteLocation(int id) async {
    final db = await database;
    await db.delete(_locTable, where: 'id = ?', whereArgs: [id]);
  }

  /// DELETE: hapus semua lokasi tersimpan.
  Future<void> deleteAllLocations() async {
    final db = await database;
    await db.delete(_locTable);
  }
}
