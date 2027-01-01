import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';

/// Local persistence for offline downloads metadata, cached songs,
/// and last playback session resume.
/// Uses `sqflite` on Android/iOS and gracefully falls back to `SharedPreferences` on Web.
class LocalDbService {
  Database? _db;
  static const String _webDownloadsKey = 'raaga_web_downloads';
  static const String _lastSongKey = 'raaga_last_song';
  static const String _lastPosKey = 'raaga_last_position_ms';

  Future<void> init() async {
    if (kIsWeb) return;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, 'raaga_offline.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE offline_songs (
            id TEXT PRIMARY KEY,
            song_json TEXT NOT NULL,
            local_path TEXT NOT NULL,
            file_size INTEGER NOT NULL DEFAULT 0,
            downloaded_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE cached_songs (
            id TEXT PRIMARY KEY,
            song_json TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<void> saveOfflineSong(Song song, String localPath, int fileSize) async {
    final stored = song.copyWith(localFilePath: localPath);
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final list = await getOfflineSongs();
      final updated = [...list.where((s) => s.id != song.id), stored];
      await prefs.setString(_webDownloadsKey, jsonEncode(updated.map((s) => s.toJson()).toList()));
      return;
    }
    await _db!.insert(
      'offline_songs',
      {
        'id': song.id,
        'song_json': jsonEncode(stored.toJson()),
        'local_path': localPath,
        'file_size': fileSize,
        'downloaded_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Song>> getOfflineSongs() async {
    if (kIsWeb || _db == null) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_webDownloadsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List;
      return decoded.map((e) => Song.fromJson(e as Map<String, dynamic>)).toList();
    }
    final rows = await _db!.query('offline_songs', orderBy: 'downloaded_at DESC');
    return rows.map((r) {
      final map = jsonDecode(r['song_json'] as String) as Map<String, dynamic>;
      map['localFilePath'] = r['local_path'];
      return Song.fromJson(map);
    }).toList();
  }

  Future<void> deleteOfflineSong(String id) async {
    if (kIsWeb || _db == null) return;
    await _db!.delete('offline_songs', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> getOfflineStorageBytes() async {
    if (kIsWeb || _db == null) return 0;
    final rows = await _db!.rawQuery('SELECT COALESCE(SUM(file_size), 0) AS total FROM offline_songs');
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  Future<void> savePlaybackCheckpoint(Song song, Duration position) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSongKey, jsonEncode(song.toJson()));
    await prefs.setInt(_lastPosKey, position.inMilliseconds);
  }

  Future<({Song song, Duration position})?> restorePlaybackCheckpoint() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastSongKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final song = Song.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final ms = prefs.getInt(_lastPosKey) ?? 0;
      return (song: song, position: Duration(milliseconds: ms));
    } catch (_) {
      return null;
    }
  }
}
