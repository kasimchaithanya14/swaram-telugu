enum PlaybackMode { fullStream, preview30s, externalOnly, localFile }

PlaybackMode parsePlaybackMode(String? raw) {
  switch (raw) {
    case 'full_stream':
      return PlaybackMode.fullStream;
    case 'preview_30s':
      return PlaybackMode.preview30s;
    case 'local_file':
      return PlaybackMode.localFile;
    case 'external_only':
    default:
      return PlaybackMode.externalOnly;
  }
}

class QualityStreamOption {
  final String url;
  final String format;
  final int? bitrateKbps;
  final int? sizeBytes;
  final String label;

  const QualityStreamOption({
    required this.url,
    required this.format,
    this.bitrateKbps,
    this.sizeBytes,
    required this.label,
  });

  factory QualityStreamOption.fromJson(Map<String, dynamic> j) => QualityStreamOption(
        url: j['url']?.toString() ?? '',
        format: j['format']?.toString() ?? 'mp3',
        bitrateKbps: (j['bitrateKbps'] as num?)?.toInt(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt(),
        label: j['label']?.toString() ?? 'Audio',
      );

  Map<String, dynamic> toJson() => {
        'url': url,
        'format': format,
        'bitrateKbps': bitrateKbps,
        'sizeBytes': sizeBytes,
        'label': label,
      };
}

class Song {
  final String id;
  final String dedupKey;
  final String title;
  final String? titleTelugu;
  final String? movieName;
  final String? albumName;
  final List<String> singers;
  final String? musicDirector;
  final String? lyricist;
  final List<String> actors;
  final int durationMs;
  final int? releaseYear;
  final String language;
  final String? genre;
  final List<String> moods;
  final String? artworkUrl;
  final String providerId;
  final String providerName;
  final PlaybackMode playbackMode;
  final String? streamUrl;
  final String? downloadUrl;
  final String? officialUrl;
  final Map<String, QualityStreamOption> qualityStreams;
  final int? bitrateKbps;
  final int? fileSizeBytes;
  final bool isDownloadable;
  final String? licenseInfo;
  final String? lyricsText;
  final String? lyricsTelugu;
  final String? lyricsTranslit;
  final String? lyricsSyncedLrc;
  final String? lyricsSource;
  final String? localFilePath;
  final int playCount;
  final String? recommendationSource;

  const Song({
    required this.id,
    required this.dedupKey,
    required this.title,
    this.titleTelugu,
    this.movieName,
    this.albumName,
    this.singers = const [],
    this.musicDirector,
    this.lyricist,
    this.actors = const [],
    this.durationMs = 0,
    this.releaseYear,
    this.language = 'Telugu',
    this.genre,
    this.moods = const [],
    this.artworkUrl,
    required this.providerId,
    this.providerName = '',
    this.playbackMode = PlaybackMode.externalOnly,
    this.streamUrl,
    this.downloadUrl,
    this.officialUrl,
    this.qualityStreams = const {},
    this.bitrateKbps,
    this.fileSizeBytes,
    this.isDownloadable = false,
    this.licenseInfo,
    this.lyricsText,
    this.lyricsTelugu,
    this.lyricsTranslit,
    this.lyricsSyncedLrc,
    this.lyricsSource,
    this.localFilePath,
    this.playCount = 0,
    this.recommendationSource,
  });

  bool get isFullLength =>
      (localFilePath != null && localFilePath!.isNotEmpty) ||
      playbackMode == PlaybackMode.localFile ||
      playbackMode == PlaybackMode.fullStream;

  bool get isPreviewOnly => !isFullLength && playbackMode == PlaybackMode.preview30s;

  /// Picks the actual best available original stream URL matching the user's preferred quality.
  /// Never fakes or upscales audio quality.
  ({String url, String label, String format})? resolveStreamForQuality(String preferredQuality) {
    final fallbackOrder = switch (preferredQuality) {
      'lossless' => ['lossless', 'very_high', 'high', 'standard'],
      'very_high' => ['very_high', 'high', 'lossless', 'standard'],
      'standard' => ['standard', 'high', 'very_high', 'lossless'],
      _ => ['high', 'very_high', 'standard', 'lossless'],
    };

    for (final tier in fallbackOrder) {
      final opt = qualityStreams[tier];
      if (opt != null && opt.url.isNotEmpty) {
        return (url: opt.url, label: opt.label, format: opt.format);
      }
    }
    if (streamUrl != null && streamUrl!.isNotEmpty) {
      final cleanPath = Uri.tryParse(streamUrl!)?.path.toLowerCase() ?? '';
      final ext = cleanPath.endsWith('.flac')
          ? 'flac'
          : cleanPath.endsWith('.m4a')
              ? 'm4a'
              : cleanPath.endsWith('.ogg')
                  ? 'ogg'
                  : cleanPath.endsWith('.wav')
                      ? 'wav'
                      : 'mp3';
      final label = isPreviewOnly
          ? '30s Preview Clip'
          : bitrateKbps != null
              ? 'Original • ~$bitrateKbps kbps'
              : 'Original Quality';
      return (url: streamUrl!, label: label, format: ext);
    }
    return null;
  }

  String get singersDisplay => singers.isEmpty ? 'Telugu Artist' : singers.join(', ');
  String get subtitleDisplay => [
        if (singers.isNotEmpty) singers.first,
        if (movieName != null && movieName!.isNotEmpty) movieName!,
      ].join(' • ');

  bool get canPlayInApp =>
      (localFilePath != null && localFilePath!.isNotEmpty) ||
      (streamUrl != null && streamUrl!.isNotEmpty && playbackMode != PlaybackMode.externalOnly);

  String get playbackBadge {
    if (localFilePath != null && localFilePath!.isNotEmpty) return 'Offline';
    if (providerId == 'youtube_meta') return 'Full Song';
    switch (playbackMode) {
      case PlaybackMode.localFile:
        return 'Library';
      case PlaybackMode.fullStream:
        return 'Full Audio';
      case PlaybackMode.preview30s:
        return '30s Preview';
      case PlaybackMode.externalOnly:
        return 'Open Official';
    }
  }

  factory Song.fromJson(Map<String, dynamic> j) => Song(
        id: j['id']?.toString() ?? '',
        dedupKey: j['dedupKey']?.toString() ?? j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? 'Unknown Track',
        titleTelugu: j['titleTelugu']?.toString(),
        movieName: j['movieName']?.toString(),
        albumName: j['albumName']?.toString(),
        singers: (j['singers'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        musicDirector: j['musicDirector']?.toString(),
        lyricist: j['lyricist']?.toString(),
        actors: (j['actors'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        releaseYear: (j['releaseYear'] as num?)?.toInt(),
        language: j['language']?.toString() ?? 'Telugu',
        genre: j['genre']?.toString(),
        moods: (j['moods'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        artworkUrl: j['artworkUrl']?.toString(),
        providerId: j['providerId']?.toString() ?? 'unknown',
        providerName: j['providerName']?.toString() ?? '',
        playbackMode: parsePlaybackMode(j['playbackMode']?.toString()),
        streamUrl: j['streamUrl']?.toString(),
        downloadUrl: j['downloadUrl']?.toString(),
        officialUrl: j['officialUrl']?.toString(),
        qualityStreams: (j['qualityStreams'] as Map?)?.map(
              (k, v) => MapEntry(
                k.toString(),
                QualityStreamOption.fromJson(Map<String, dynamic>.from(v as Map)),
              ),
            ) ??
            const {},
        bitrateKbps: (j['bitrateKbps'] as num?)?.toInt(),
        fileSizeBytes: (j['fileSizeBytes'] as num?)?.toInt(),
        isDownloadable: j['isDownloadable'] == true &&
            parsePlaybackMode(j['playbackMode']?.toString()) != PlaybackMode.preview30s &&
            parsePlaybackMode(j['playbackMode']?.toString()) != PlaybackMode.externalOnly,
        licenseInfo: j['licenseInfo']?.toString(),
        lyricsText: j['lyricsText']?.toString(),
        lyricsTelugu: j['lyricsTelugu']?.toString(),
        lyricsTranslit: j['lyricsTranslit']?.toString(),
        lyricsSyncedLrc: j['lyricsSyncedLrc']?.toString(),
        lyricsSource: j['lyricsSource']?.toString(),
        localFilePath: j['localFilePath']?.toString(),
        playCount: (j['playCount'] as num?)?.toInt() ?? 0,
        recommendationSource: j['recommendationSource']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'dedupKey': dedupKey,
        'title': title,
        'titleTelugu': titleTelugu,
        'movieName': movieName,
        'albumName': albumName,
        'singers': singers,
        'musicDirector': musicDirector,
        'lyricist': lyricist,
        'actors': actors,
        'durationMs': durationMs,
        'releaseYear': releaseYear,
        'language': language,
        'genre': genre,
        'moods': moods,
        'artworkUrl': artworkUrl,
        'providerId': providerId,
        'providerName': providerName,
        'playbackMode': playbackMode.name,
        'streamUrl': streamUrl,
        'downloadUrl': downloadUrl,
        'officialUrl': officialUrl,
        'qualityStreams': qualityStreams.map((k, v) => MapEntry(k, v.toJson())),
        'bitrateKbps': bitrateKbps,
        'fileSizeBytes': fileSizeBytes,
        'isDownloadable': isDownloadable,
        'licenseInfo': licenseInfo,
        'lyricsText': lyricsText,
        'lyricsTelugu': lyricsTelugu,
        'lyricsTranslit': lyricsTranslit,
        'lyricsSyncedLrc': lyricsSyncedLrc,
        'lyricsSource': lyricsSource,
        'localFilePath': localFilePath,
        'playCount': playCount,
      };

  Song copyWith({String? localFilePath}) => Song(
        id: id,
        dedupKey: dedupKey,
        title: title,
        titleTelugu: titleTelugu,
        movieName: movieName,
        albumName: albumName,
        singers: singers,
        musicDirector: musicDirector,
        lyricist: lyricist,
        actors: actors,
        durationMs: durationMs,
        releaseYear: releaseYear,
        language: language,
        genre: genre,
        moods: moods,
        artworkUrl: artworkUrl,
        providerId: providerId,
        providerName: providerName,
        playbackMode: playbackMode,
        streamUrl: streamUrl,
        downloadUrl: downloadUrl,
        officialUrl: officialUrl,
        qualityStreams: qualityStreams,
        bitrateKbps: bitrateKbps,
        fileSizeBytes: fileSizeBytes,
        isDownloadable: isDownloadable,
        licenseInfo: licenseInfo,
        lyricsText: lyricsText,
        lyricsTelugu: lyricsTelugu,
        lyricsTranslit: lyricsTranslit,
        lyricsSyncedLrc: lyricsSyncedLrc,
        lyricsSource: lyricsSource,
        localFilePath: localFilePath ?? this.localFilePath,
        playCount: playCount,
        recommendationSource: recommendationSource,
      );
}

class ArtistSummary {
  final String id;
  final String name;
  final String? nameTelugu;
  final List<String> roles;
  final String? imageUrl;
  final String? biography;
  final bool isFavorite;

  const ArtistSummary({
    required this.id,
    required this.name,
    this.nameTelugu,
    this.roles = const [],
    this.imageUrl,
    this.biography,
    this.isFavorite = false,
  });

  factory ArtistSummary.fromJson(Map<String, dynamic> j) => ArtistSummary(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        nameTelugu: j['nameTelugu']?.toString(),
        roles: (j['roles'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        imageUrl: j['imageUrl']?.toString(),
        biography: j['biography']?.toString(),
        isFavorite: j['isFavorite'] == true,
      );
}

class MusicSection {
  final String id;
  final String title;
  final String? titleTelugu;
  final String categoryType;
  final String accentColor;
  final String? searchQuery;
  final List<Song> songs;

  const MusicSection({
    required this.id,
    required this.title,
    this.titleTelugu,
    required this.categoryType,
    this.accentColor = '#FF7A3D',
    this.searchQuery,
    this.songs = const [],
  });

  factory MusicSection.fromJson(Map<String, dynamic> j) => MusicSection(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        titleTelugu: j['titleTelugu']?.toString(),
        categoryType: j['categoryType']?.toString() ?? 'section',
        accentColor: j['accentColor']?.toString() ?? '#FF7A3D',
        searchQuery: j['searchQuery']?.toString(),
        songs: (j['songs'] as List?)
                ?.map((e) => Song.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class PlaylistSummary {
  final String id;
  final String name;
  final String? description;
  final String? coverUrl;
  final bool isAuto;
  final String? autoKey;
  final int trackCount;

  const PlaylistSummary({
    required this.id,
    required this.name,
    this.description,
    this.coverUrl,
    this.isAuto = false,
    this.autoKey,
    this.trackCount = 0,
  });

  factory PlaylistSummary.fromJson(Map<String, dynamic> j) => PlaylistSummary(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        description: j['description']?.toString(),
        coverUrl: j['coverUrl']?.toString(),
        isAuto: j['isAuto'] == true,
        autoKey: j['autoKey']?.toString(),
        trackCount: (j['trackCount'] as num?)?.toInt() ?? 0,
      );
}

class ProviderInfo {
  final String id;
  final String displayName;
  final String providerType;
  final bool requiresApiKey;
  final bool isConfigured;
  final bool isEnabled;
  final bool allowsStreaming;
  final bool allowsDownload;
  final String attributionText;

  const ProviderInfo({
    required this.id,
    required this.displayName,
    required this.providerType,
    required this.requiresApiKey,
    required this.isConfigured,
    this.isEnabled = true,
    required this.allowsStreaming,
    required this.allowsDownload,
    this.attributionText = '',
  });

  factory ProviderInfo.fromJson(Map<String, dynamic> j) => ProviderInfo(
        id: j['id']?.toString() ?? '',
        displayName: j['displayName']?.toString() ?? '',
        providerType: j['providerType']?.toString() ?? '',
        requiresApiKey: j['requiresApiKey'] == true,
        isConfigured: j['isConfigured'] == true,
        isEnabled: j['isEnabled'] != false,
        allowsStreaming: j['allowsStreaming'] == true,
        allowsDownload: j['allowsDownload'] == true,
        attributionText: j['attributionText']?.toString() ?? '',
      );
}

enum DownloadStatus { queued, downloading, paused, completed, failed, cancelled }

class DownloadItem {
  final Song song;
  DownloadStatus status;
  double progress;
  String? localPath;
  int bytesDownloaded;
  int totalBytes;
  String? errorMessage;

  DownloadItem({
    required this.song,
    this.status = DownloadStatus.queued,
    this.progress = 0,
    this.localPath,
    this.bytesDownloaded = 0,
    this.totalBytes = 0,
    this.errorMessage,
  });
}

class LyricsPayload {
  final bool available;
  final String? lyricsText;
  final String? lyricsTelugu;
  final String? lyricsTranslit;
  final String? lyricsSyncedLrc;
  final String? source;
  final bool isSynchronized;
  final String? notice;

  const LyricsPayload({
    required this.available,
    this.lyricsText,
    this.lyricsTelugu,
    this.lyricsTranslit,
    this.lyricsSyncedLrc,
    this.source,
    this.isSynchronized = false,
    this.notice,
  });

  factory LyricsPayload.fromJson(Map<String, dynamic> j) => LyricsPayload(
        available: j['available'] == true,
        lyricsText: j['lyricsText']?.toString(),
        lyricsTelugu: j['lyricsTelugu']?.toString(),
        lyricsTranslit: j['lyricsTranslit']?.toString(),
        lyricsSyncedLrc: j['lyricsSyncedLrc']?.toString(),
        source: j['source']?.toString(),
        isSynchronized: j['isSynchronized'] == true,
        notice: j['notice']?.toString(),
      );
}

class LibraryStats {
  final int totalPlays;
  final int totalListeningMinutes;
  final int favoritesCount;
  final int customPlaylistsCount;
  final List<Song> topSongs;
  final List<Map<String, dynamic>> topArtists;

  const LibraryStats({
    this.totalPlays = 0,
    this.totalListeningMinutes = 0,
    this.favoritesCount = 0,
    this.customPlaylistsCount = 0,
    this.topSongs = const [],
    this.topArtists = const [],
  });

  factory LibraryStats.fromJson(Map<String, dynamic> j) => LibraryStats(
        totalPlays: (j['totalPlays'] as num?)?.toInt() ?? 0,
        totalListeningMinutes: (j['totalListeningMinutes'] as num?)?.toInt() ?? 0,
        favoritesCount: (j['favoritesCount'] as num?)?.toInt() ?? 0,
        customPlaylistsCount: (j['customPlaylistsCount'] as num?)?.toInt() ?? 0,
        topSongs: (j['topSongs'] as List?)
                ?.map((e) => Song.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        topArtists: (j['topArtists'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            const [],
      );
}
