import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/audio_player_service.dart';
import '../services/download_manager.dart';
import '../services/local_db_service.dart';

class AppState extends ChangeNotifier {
  final ApiClient api;
  final LocalDbService localDb;
  final DownloadManager downloads;
  final RaagaAudioHandler audio;

  String appName = AppConfig.defaultAppName;
  ThemeMode themeMode = ThemeMode.light;
  String language = 'en';
  bool isOffline = false;
  bool isLoadingHome = false;
  bool isBackendConnected = false;

  // Auth
  String? authToken;
  Map<String, dynamic>? currentUser;

  // Discover data
  Song? featuredSong;
  List<MusicSection> sections = [];
  List<Song> recentlyPlayed = [];
  List<Song> recommended = [];
  List<ArtistSummary> topSingers = [];
  List<ArtistSummary> musicDirectors = [];
  List<ProviderInfo> providers = [];

  // Library data
  List<Song> favorites = [];
  List<Song> mostPlayed = [];
  List<PlaylistSummary> playlists = [];
  LibraryStats stats = const LibraryStats();

  // Settings map
  Map<String, dynamic> settings = {};

  StreamSubscription<List<ConnectivityResult>>? _connSub;

  AppState({
    required this.api,
    required this.localDb,
    required this.downloads,
    required this.audio,
  });

  bool get isAdminAuthenticated => authToken != null && authToken!.isNotEmpty;
  bool isFavorite(String songId) => favorites.any((s) => s.id == songId);

  Future<void> bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('raaga_api_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      api.baseUrl = savedUrl;
    }
    authToken = prefs.getString('raaga_auth_token');
    api.authToken = authToken;
    final savedTheme = prefs.getString('raaga_theme_mode');
    if (savedTheme == 'dark') themeMode = ThemeMode.dark;
    if (savedTheme == 'light') themeMode = ThemeMode.light;
    final savedName = prefs.getString('raaga_app_name');
    if (savedName != null && savedName.isNotEmpty && savedName != 'RAAGA' && savedName != 'SWARAM') {
      appName = savedName;
    } else {
      appName = AppConfig.defaultAppName;
      await prefs.setString('raaga_app_name', appName);
    }

    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final nowOffline = results.every((r) => r == ConnectivityResult.none);
      if (nowOffline != isOffline) {
        isOffline = nowOffline;
        notifyListeners();
      }
    });

    await downloads.loadOfflineLibrary();
    await loadHome();
    await loadLibrary();
    await loadSettings();
  }

  Future<void> setApiBaseUrl(String newUrl) async {
    final clean = newUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty) return;
    api.baseUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('raaga_api_url', clean);
    await loadHome();
    await loadLibrary();
  }

  Future<void> loadHome() async {
    isLoadingHome = true;
    notifyListeners();
    try {
      isBackendConnected = await api.checkHealth();
      if (!isBackendConnected) {
        isLoadingHome = false;
        notifyListeners();
        return;
      }
      final data = await api.getHome();
      if (data['featured'] != null) {
        featuredSong = Song.fromJson(data['featured'] as Map<String, dynamic>);
      }
      sections = (data['sections'] as List? ?? [])
          .map((e) => MusicSection.fromJson(e as Map<String, dynamic>))
          .toList();
      recentlyPlayed = (data['recentlyPlayed'] as List? ?? [])
          .map((e) => Song.fromJson(e as Map<String, dynamic>))
          .toList();
      recommended = (data['recommended'] as List? ?? [])
          .map((e) => Song.fromJson(e as Map<String, dynamic>))
          .toList();
      topSingers = (data['topSingers'] as List? ?? [])
          .map((e) => ArtistSummary.fromJson(e as Map<String, dynamic>))
          .toList();
      musicDirectors = (data['musicDirectors'] as List? ?? [])
          .map((e) => ArtistSummary.fromJson(e as Map<String, dynamic>))
          .toList();
      providers = (data['providers'] as List? ?? [])
          .map((e) => ProviderInfo.fromJson(e as Map<String, dynamic>))
          .toList();

      // If catalog cache is empty, fetch real authorized Telugu music automatically once
      final totalTracks = (data['totalCatalogTracks'] as num?)?.toInt() ?? 0;
      if (totalTracks == 0) {
        unawaited(refreshOnlineCatalog());
      }
    } catch (_) {
      isBackendConnected = false;
    } finally {
      isLoadingHome = false;
      notifyListeners();
    }
  }

  Future<void> refreshOnlineCatalog({List<String>? categoryIds}) async {
    try {
      await api.refreshOnline(categoryIds: categoryIds);
      await loadHome();
    } catch (_) {}
  }

  Future<void> loadLibrary() async {
    try {
      final data = await api.getLibrary();
      favorites = (data['favorites'] as List? ?? [])
          .map((e) => Song.fromJson(e as Map<String, dynamic>))
          .toList();
      recentlyPlayed = (data['recentlyPlayed'] as List? ?? [])
          .map((e) => Song.fromJson(e as Map<String, dynamic>))
          .toList();
      mostPlayed = (data['mostPlayed'] as List? ?? [])
          .map((e) => Song.fromJson(e as Map<String, dynamic>))
          .toList();
      playlists = (data['playlists'] as List? ?? [])
          .map((e) => PlaylistSummary.fromJson(e as Map<String, dynamic>))
          .toList();
      stats = await api.getStats();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadSettings() async {
    try {
      settings = await api.getSettings();
      if (settings['appName'] is String && (settings['appName'] as String).isNotEmpty) {
        appName = settings['appName'] as String;
      }
      if (settings['language'] is String) language = settings['language'] as String;
      if (settings['audioQuality'] is String) {
        await audio.setPreferredQuality(settings['audioQuality'] as String);
      }
      if (settings['themeMode'] == 'light') themeMode = ThemeMode.light;
      if (settings['themeMode'] == 'dark') themeMode = ThemeMode.dark;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateThemeMode(ThemeMode mode) async {
    themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('raaga_theme_mode', mode == ThemeMode.light ? 'light' : 'dark');
    notifyListeners();
    try {
      await api.saveSettings({'themeMode': mode == ThemeMode.light ? 'light' : 'dark'});
    } catch (_) {}
  }

  Future<void> updateSetting(String key, dynamic value) async {
    settings[key] = value;
    if (key == 'appName' && value is String && value.trim().isNotEmpty) {
      appName = value.trim();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('raaga_app_name', appName);
    }
    if (key == 'language' && value is String) language = value;
    if (key == 'audioQuality' && value is String) {
      await audio.setPreferredQuality(value, reloadCurrent: true);
    }
    notifyListeners();
    try {
      await api.saveSettings({key: value});
    } catch (_) {}
  }

  Future<void> toggleFavorite(Song song) async {
    final already = isFavorite(song.id);
    if (already) {
      favorites.removeWhere((s) => s.id == song.id);
      notifyListeners();
      try {
        await api.removeFavorite(song.id);
      } catch (_) {}
    } else {
      favorites.insert(0, song);
      notifyListeners();
      try {
        await api.addFavorite(song.id);
      } catch (_) {}
    }
    await loadLibrary();
  }

  Future<void> playSong(Song song, {List<Song>? queue}) async {
    final offline = downloads.getOfflineSong(song.id);
    await audio.playSong(offline ?? song, newQueue: queue);
  }

  Future<void> login(String username, String password) async {
    final res = await api.login(username, password);
    authToken = res['token'] as String?;
    currentUser = res['user'] as Map<String, dynamic>?;
    api.authToken = authToken;
    final prefs = await SharedPreferences.getInstance();
    if (authToken != null) await prefs.setString('raaga_auth_token', authToken!);
    notifyListeners();
  }

  Future<void> logout() async {
    authToken = null;
    currentUser = null;
    api.authToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('raaga_auth_token');
    notifyListeners();
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }
}
