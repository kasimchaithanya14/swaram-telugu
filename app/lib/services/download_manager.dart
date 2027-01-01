import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/models.dart';
import 'local_db_service.dart';

/// Complete offline download manager for explicitly AUTHORIZED tracks only.
/// Supports pause, resume (HTTP Range), cancel, retry, progress, deletion,
/// and total local storage reporting.
class DownloadManager extends ChangeNotifier {
  final LocalDbService localDb;
  final Map<String, DownloadItem> _items = {};
  final Map<String, http.Client> _activeClients = {};
  final Set<String> _pausedIds = {};
  final Set<String> _cancelledIds = {};
  List<Song> _offlineSongs = [];
  int _totalStorageBytes = 0;

  DownloadManager({required this.localDb});

  List<DownloadItem> get activeDownloads =>
      _items.values.where((i) => i.status == DownloadStatus.downloading || i.status == DownloadStatus.queued || i.status == DownloadStatus.paused).toList();

  List<DownloadItem> get failedDownloads =>
      _items.values.where((i) => i.status == DownloadStatus.failed).toList();

  List<Song> get offlineSongs => List.unmodifiable(_offlineSongs);
  int get totalStorageBytes => _totalStorageBytes;

  bool isDownloaded(String songId) => _offlineSongs.any((s) => s.id == songId);
  Song? getOfflineSong(String songId) {
    for (final s in _offlineSongs) {
      if (s.id == songId) return s;
    }
    return null;
  }

  DownloadItem? getStatus(String songId) => _items[songId];

  Future<void> loadOfflineLibrary() async {
    _offlineSongs = await localDb.getOfflineSongs();
    _totalStorageBytes = await localDb.getOfflineStorageBytes();
    notifyListeners();
  }

  Future<String?> downloadSong(Song song) async {
    if (!song.isDownloadable || song.downloadUrl == null || song.downloadUrl!.isEmpty) {
      return 'Downloads are not permitted for this provider.';
    }
    if (kIsWeb) {
      return 'Offline file downloads are supported on Android/iOS builds.';
    }

    final item = _items.putIfAbsent(song.id, () => DownloadItem(song: song));
    item.status = DownloadStatus.downloading;
    item.errorMessage = null;
    _pausedIds.remove(song.id);
    _cancelledIds.remove(song.id);
    notifyListeners();

    final client = http.Client();
    _activeClients[song.id] = client;

    try {
      final baseDir = await getApplicationDocumentsDirectory();
      final dlDir = Directory(p.join(baseDir.path, 'raaga_downloads'));
      await dlDir.create(recursive: true);
      final safeId = song.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final filePath = p.join(dlDir.path, '$safeId.mp3');
      final file = File(filePath);
      final existingBytes = await file.exists() ? await file.length() : 0;

      final req = http.Request('GET', Uri.parse(song.downloadUrl!));
      if (existingBytes > 0) {
        req.headers['Range'] = 'bytes=$existingBytes-';
      }

      final response = await client.send(req);
      if (response.statusCode >= 400 && response.statusCode != 416) {
        throw Exception('Server returned HTTP ${response.statusCode}');
      }

      final append = response.statusCode == 206 && existingBytes > 0;
      final total = (response.contentLength ?? 0) + (append ? existingBytes : 0);
      item.totalBytes = total;
      item.bytesDownloaded = append ? existingBytes : 0;

      final sink = file.openWrite(mode: append ? FileMode.append : FileMode.write);
      await for (final chunk in response.stream) {
        if (_cancelledIds.contains(song.id)) {
          await sink.close();
          if (await file.exists()) await file.delete();
          item.status = DownloadStatus.cancelled;
          notifyListeners();
          return 'Download cancelled';
        }
        if (_pausedIds.contains(song.id)) {
          await sink.close();
          item.status = DownloadStatus.paused;
          notifyListeners();
          return null;
        }
        sink.add(chunk);
        item.bytesDownloaded += chunk.length;
        if (total > 0) {
          item.progress = (item.bytesDownloaded / total).clamp(0.0, 1.0);
        }
        notifyListeners();
      }
      await sink.close();

      final size = await file.length();
      item.progress = 1.0;
      item.status = DownloadStatus.completed;
      item.localPath = filePath;
      await localDb.saveOfflineSong(song, filePath, size);
      await loadOfflineLibrary();
      return null;
    } catch (e) {
      item.status = DownloadStatus.failed;
      item.errorMessage = e.toString();
      notifyListeners();
      return 'Download failed: $e';
    } finally {
      _activeClients.remove(song.id);
      client.close();
    }
  }

  void pauseDownload(String songId) {
    _pausedIds.add(songId);
    final item = _items[songId];
    if (item != null) {
      item.status = DownloadStatus.paused;
      notifyListeners();
    }
  }

  Future<void> resumeDownload(Song song) => downloadSong(song);

  void cancelDownload(String songId) {
    _cancelledIds.add(songId);
    _activeClients[songId]?.close();
    _items.remove(songId);
    notifyListeners();
  }

  Future<void> deleteOfflineSong(String songId) async {
    final song = getOfflineSong(songId);
    if (song?.localFilePath != null && !kIsWeb) {
      final f = File(song!.localFilePath!);
      if (await f.exists()) await f.delete();
    }
    await localDb.deleteOfflineSong(songId);
    _items.remove(songId);
    await loadOfflineLibrary();
  }

  String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
