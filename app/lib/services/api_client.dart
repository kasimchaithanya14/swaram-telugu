import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/models.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
  @override
  String toString() => message;
}

class ApiClient {
  String baseUrl;
  String? authToken;

  ApiClient({String? baseUrl, this.authToken})
      : baseUrl = (baseUrl ?? AppConfig.defaultApiBaseUrl).replaceAll(RegExp(r'/+$'), '');

  Map<String, String> _headers({bool jsonBody = false}) => {
        if (jsonBody) 'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (authToken != null && authToken!.isNotEmpty) 'Authorization': 'Bearer $authToken',
      };

  Future<Map<String, dynamic>> _get(String path) async {
    final res = await http
        .get(Uri.parse('$baseUrl$path'), headers: _headers())
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Map<String, dynamic>> _post(String path, [Map<String, dynamic>? body]) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: _headers(jsonBody: true),
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(const Duration(seconds: 25));
    return _decode(res);
  }

  Future<Map<String, dynamic>> _patch(String path, Map<String, dynamic> body) async {
    final res = await http
        .patch(
          Uri.parse('$baseUrl$path'),
          headers: _headers(jsonBody: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Map<String, dynamic>> _put(String path, Map<String, dynamic> body) async {
    final res = await http
        .put(
          Uri.parse('$baseUrl$path'),
          headers: _headers(jsonBody: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Map<String, dynamic>> _delete(String path) async {
    final res = await http
        .delete(Uri.parse('$baseUrl$path'), headers: _headers())
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Map<String, dynamic> _decode(http.Response res) {
    final text = res.body.isEmpty ? '{}' : utf8.decode(res.bodyBytes);
    final data = jsonDecode(text) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw ApiException(res.statusCode, data['error']?.toString() ?? 'Request failed');
    }
    return data;
  }

  // Health
  Future<bool> checkHealth() async {
    try {
      final data = await _get('/health');
      return data['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  // Auth
  Future<Map<String, dynamic>> login(String username, String password) =>
      _post('/api/auth/login', {'username': username, 'password': password});

  // Discover & Explore
  Future<Map<String, dynamic>> getHome() => _get('/api/discover/home');
  Future<Map<String, dynamic>> refreshOnline({List<String>? categoryIds}) => _post(
        '/api/discover/refresh-online',
        categoryIds == null ? {} : {'categoryIds': categoryIds},
      );

  Future<Map<String, dynamic>> getExplore({
    String type = 'all',
    String sort = 'popular',
    String genre = '',
    String mood = '',
    String decade = '',
  }) {
    final qp = {
      'type': type,
      'sort': sort,
      if (genre.isNotEmpty) 'genre': genre,
      if (mood.isNotEmpty) 'mood': mood,
      if (decade.isNotEmpty) 'decade': decade,
    };
    final qs = Uri(queryParameters: qp).query;
    return _get('/api/discover/explore?$qs');
  }

  Future<List<ProviderInfo>> getProviders() async {
    final data = await _get('/api/discover/providers');
    return (data['providers'] as List? ?? [])
        .map((e) => ProviderInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // Search
  Future<Map<String, dynamic>> search(String q, {String field = 'all', bool online = true, bool fullOnly = false}) {
    final qs = Uri(queryParameters: {
      'q': q,
      'field': field,
      'online': online ? 'true' : 'false',
      'fullOnly': fullOnly ? 'true' : 'false',
    }).query;
    return _get('/api/search?$qs');
  }

  Future<Song> getSong(String songId) async =>
      Song.fromJson(await _get('/api/songs/$songId'));

  Future<Map<String, dynamic>> getSearchSuggestions(String q) =>
      _get('/api/search/suggestions?q=${Uri.encodeQueryComponent(q)}');
  Future<void> clearSearchHistory() async => _delete('/api/search/history');

  // Songs, Lyrics, Artists, Albums
  Future<LyricsPayload> getLyrics(String songId) async =>
      LyricsPayload.fromJson(await _get('/api/songs/$songId/lyrics'));

  Future<void> recordPlay(String songId, {int durationPlayedMs = 0, bool completed = false, String source = 'app'}) async {
    await _post('/api/songs/$songId/play', {
      'durationPlayedMs': durationPlayedMs,
      'completed': completed,
      'sourceContext': source,
    });
  }

  Future<Map<String, dynamic>> getArtist(String name) =>
      _get('/api/songs/artist/${Uri.encodeComponent(name)}');

  Future<Map<String, dynamic>> getAlbum(String title) =>
      _get('/api/songs/album/${Uri.encodeComponent(title)}');

  // Library & Playlists
  Future<Map<String, dynamic>> getLibrary() => _get('/api/library');
  Future<LibraryStats> getStats() async => LibraryStats.fromJson(await _get('/api/library/stats'));
  Future<void> addFavorite(String songId) async => _post('/api/library/favorites/$songId');
  Future<void> removeFavorite(String songId) async => _delete('/api/library/favorites/$songId');
  Future<void> clearListeningHistory() async => _delete('/api/library/history');

  Future<PlaylistSummary> createPlaylist(String name, {String? description}) async {
    final data = await _post('/api/library/playlists', {'name': name, 'description': description});
    return PlaylistSummary.fromJson(data);
  }

  Future<Map<String, dynamic>> getPlaylistDetail(String id) => _get('/api/library/playlists/$id');
  Future<void> renamePlaylist(String id, String name, {String? description}) async =>
      _patch('/api/library/playlists/$id', {'name': name, if (description != null) 'description': description});
  Future<void> deletePlaylist(String id) async => _delete('/api/library/playlists/$id');
  Future<void> addSongToPlaylist(String playlistId, String songId) async =>
      _post('/api/library/playlists/$playlistId/songs', {'songId': songId});
  Future<void> removeSongFromPlaylist(String playlistId, String songId) async =>
      _delete('/api/library/playlists/$playlistId/songs/$songId');
  Future<void> reorderPlaylist(String playlistId, List<String> songIds) async =>
      _put('/api/library/playlists/$playlistId/reorder', {'songIds': songIds});

  // Radio (Live 24/7 Telugu FM Stations + Personal Seed Radio)
  Future<List<Map<String, dynamic>>> getLiveRadioStations({String tag = 'all', String q = ''}) async {
    final qs = Uri(queryParameters: {
      if (tag.isNotEmpty && tag != 'all') 'tag': tag,
      if (q.isNotEmpty) 'q': q,
    }).query;
    final data = await _get('/api/radio/stations${qs.isEmpty ? '' : '?$qs'}');
    return (data['stations'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Song>> startRadio(String seedType, String seedValue) async {
    final data = await _post('/api/radio/session', {'seedType': seedType, 'seedValue': seedValue});
    return (data['queue'] as List? ?? [])
        .map((e) => Song.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // Settings & Backup
  Future<Map<String, dynamic>> getSettings() async =>
      Map<String, dynamic>.from((await _get('/api/settings'))['settings'] as Map? ?? {});
  Future<void> saveSettings(Map<String, dynamic> settings) async =>
      _put('/api/settings', {'settings': settings});
  Future<Map<String, dynamic>> exportBackup() => _get('/api/settings/backup');
  Future<void> restoreBackup(Map<String, dynamic> backup) async => _post('/api/settings/restore', backup);

  // Admin
  Future<List<Song>> adminListSongs() async {
    final data = await _get('/api/admin/songs');
    return (data['songs'] as List? ?? [])
        .map((e) => Song.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> adminAddSong(
    Map<String, String> fields, {
    File? audioFile,
    File? artworkFile,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/admin/songs'));
    if (authToken != null && authToken!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $authToken';
    }
    req.fields.addAll(fields);
    if (audioFile != null) {
      req.files.add(await http.MultipartFile.fromPath('audio', audioFile.path));
    }
    if (artworkFile != null) {
      req.files.add(await http.MultipartFile.fromPath('artwork', artworkFile.path));
    }
    final streamed = await req.send().timeout(const Duration(seconds: 120));
    final res = await http.Response.fromStream(streamed);
    return _decode(res);
  }

  Future<void> adminDeleteSong(String songId) async => _delete('/api/admin/songs/$songId');
  Future<void> adminToggleProvider(String id, bool enabled) async =>
      _patch('/api/admin/providers/$id', {'isEnabled': enabled});
  Future<Map<String, dynamic>> adminCheckAvailability() => _post('/api/admin/check-availability');
  Future<Map<String, dynamic>> adminImportFolder(String folderPath) =>
      _post('/api/admin/import-folder', {'folderPath': folderPath});

  // Official Spotify Account & Connect integration
  Future<Map<String, dynamic>> getSpotifyStatus() => _get('/api/spotify/status');
  Future<void> disconnectSpotify() async => _post('/api/spotify/logout');
  Future<Map<String, dynamic>> playOnSpotify({String? uri, List<String>? uris, String? deviceId}) =>
      _put('/api/spotify/play', {
        if (uri != null) 'uri': uri,
        if (uris != null) 'uris': uris,
        if (deviceId != null) 'deviceId': deviceId,
      });
  Future<void> pauseSpotify() async => _post('/api/spotify/pause');
  Future<Map<String, dynamic>> cleanupFillerTracks() => _post('/api/spotify/cleanup-filler');

  // Official YouTube Embedded Player (full-length free songs via official IFrame embed)
  Future<Map<String, dynamic>> getYouTubeStatus() => _get('/api/youtube/status');
  Future<Map<String, dynamic>> resolveYouTubeEmbed(String query) =>
      _get('/api/youtube/resolve?q=${Uri.encodeQueryComponent(query)}');
}
