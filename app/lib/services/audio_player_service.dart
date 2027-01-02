import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../models/models.dart';
import 'local_db_service.dart';

enum RaagaRepeatMode { off, all, one }

/// Real audio playback engine backed by `just_audio` + `audio_service` + `audio_session`.
/// Supports:
/// - Background playback on Android
/// - Lock-screen & notification media controls
/// - Bluetooth & headphone button controls
/// - Phone-call audio focus / interruption handling
/// - Gapless playback queue, shuffle, repeat one/all, seek, volume
/// - Automatic resume of last played track & position
class RaagaAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer();
  final LocalDbService localDb;
  final void Function(Song song, Duration played, bool completed)? onTrackPlayed;
  final Future<Song?> Function(String songId)? onRefreshStreamUrl;

  final List<Song> _queue = [];
  int _currentIndex = -1;
  bool _shuffle = false;
  RaagaRepeatMode _repeatMode = RaagaRepeatMode.off;
  String _preferredQuality = 'very_high';
  Timer? _checkpointTimer;

  final ValueNotifier<Song?> currentSong = ValueNotifier(null);
  final ValueNotifier<List<Song>> queueNotifier = ValueNotifier(const []);
  final ValueNotifier<bool> isPlayingNotifier = ValueNotifier(false);
  final ValueNotifier<bool> isBufferingNotifier = ValueNotifier(false);
  final ValueNotifier<Duration> positionNotifier = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> durationNotifier = ValueNotifier(Duration.zero);
  final ValueNotifier<bool> shuffleNotifier = ValueNotifier(false);
  final ValueNotifier<RaagaRepeatMode> repeatNotifier = ValueNotifier(RaagaRepeatMode.off);
  final ValueNotifier<double> volumeNotifier = ValueNotifier(1.0);
  final ValueNotifier<String?> activeQualityLabel = ValueNotifier(null);
  final ValueNotifier<String?> errorNotifier = ValueNotifier(null);
  final ValueNotifier<Duration?> sleepRemainingNotifier = ValueNotifier(null);
  Timer? _sleepTimer;

  String get preferredQuality => _preferredQuality;

  /// Sets an automatic sleep timer (in minutes). Pass `0` or `null` to cancel.
  void setSleepTimerMinutes(int? minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (minutes == null || minutes <= 0) {
      sleepRemainingNotifier.value = null;
      return;
    }
    sleepRemainingNotifier.value = Duration(minutes: minutes);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final rem = sleepRemainingNotifier.value;
      if (rem == null || rem.inSeconds <= 1) {
        timer.cancel();
        _sleepTimer = null;
        sleepRemainingNotifier.value = null;
        pause();
      } else {
        sleepRemainingNotifier.value = rem - const Duration(seconds: 1);
      }
    });
  }

  RaagaAudioHandler({required this.localDb, this.onTrackPlayed, this.onRefreshStreamUrl}) {
    _initSessionAndListeners();
  }

  Future<void> setPreferredQuality(String quality, {bool reloadCurrent = false}) async {
    _preferredQuality = quality;
    if (reloadCurrent && currentSong.value != null && isPlayingNotifier.value) {
      await _loadAndPlayCurrent(startAt: positionNotifier.value);
    }
  }

  Future<void> _initSessionAndListeners() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          if (event.type == AudioInterruptionType.duck) {
            _player.setVolume(0.35);
          } else {
            _player.pause();
          }
        } else {
          if (event.type == AudioInterruptionType.duck) {
            _player.setVolume(volumeNotifier.value);
          } else if (event.type == AudioInterruptionType.pause) {
            _player.play();
          }
        }
      });
      session.becomingNoisyEventStream.listen((_) => _player.pause());
    } catch (e) {
      debugPrint('AudioSession init warning: $e');
    }

    _player.playbackEventStream.listen((event) {
      final playing = _player.playing;
      isPlayingNotifier.value = playing;
      isBufferingNotifier.value = event.processingState == ProcessingState.loading ||
          event.processingState == ProcessingState.buffering;

      playbackState.add(playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.stop,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[event.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _currentIndex >= 0 ? _currentIndex : null,
      ));

      if (event.processingState == ProcessingState.completed) {
        final song = currentSong.value;
        if (song != null) {
          onTrackPlayed?.call(song, durationNotifier.value, true);
        }
        _handleTrackCompleted();
      }
    });

    _player.positionStream.listen((pos) => positionNotifier.value = pos);
    _player.durationStream.listen((dur) {
      if (dur != null) durationNotifier.value = dur;
    });

    _checkpointTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      final song = currentSong.value;
      if (song != null && isPlayingNotifier.value) {
        localDb.savePlaybackCheckpoint(song, positionNotifier.value);
      }
    });

    // Restore last played track metadata & position for seamless resume
    final restored = await localDb.restorePlaybackCheckpoint();
    if (restored != null) {
      currentSong.value = restored.song;
      positionNotifier.value = restored.position;
      _queue.add(restored.song);
      _currentIndex = 0;
      queueNotifier.value = List.unmodifiable(_queue);
    }
  }

  Future<void> playSong(Song song, {List<Song>? newQueue}) async {
    errorNotifier.value = null;
    if (!song.canPlayInApp) {
      errorNotifier.value =
          'This provider only permits external playback. Tap "Open Official" to listen.';
      return;
    }

    if (newQueue != null && newQueue.isNotEmpty) {
      _queue
        ..clear()
        ..addAll(newQueue.where((s) => s.canPlayInApp));
      _currentIndex = _queue.indexWhere((s) => s.id == song.id);
      if (_currentIndex < 0) {
        _queue.insert(0, song);
        _currentIndex = 0;
      }
    } else {
      final idx = _queue.indexWhere((s) => s.id == song.id);
      if (idx >= 0) {
        _currentIndex = idx;
      } else {
        _queue.add(song);
        _currentIndex = _queue.length - 1;
      }
    }
    queueNotifier.value = List.unmodifiable(_queue);
    await _loadAndPlayCurrent();
  }

  Future<void> addToQueue(Song song) async {
    if (!song.canPlayInApp) return;
    _queue.add(song);
    queueNotifier.value = List.unmodifiable(_queue);
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    _queue.removeAt(index);
    if (index < _currentIndex) _currentIndex--;
    if (_currentIndex >= _queue.length) _currentIndex = _queue.length - 1;
    queueNotifier.value = List.unmodifiable(_queue);
  }

  Future<void> _loadAndPlayCurrent({Duration startAt = Duration.zero}) async {
    if (_currentIndex < 0 || _currentIndex >= _queue.length) return;
    var song = _queue[_currentIndex];
    currentSong.value = song;
    errorNotifier.value = null;

    // Seed duration from provider metadata immediately until player resolves exact stream length
    durationNotifier.value =
        song.durationMs > 0 ? Duration(milliseconds: song.durationMs) : Duration.zero;

    mediaItem.add(MediaItem(
      id: song.id,
      title: song.title,
      artist: song.singersDisplay,
      album: song.movieName ?? song.albumName ?? 'SWARAA',
      duration: song.durationMs > 0 ? Duration(milliseconds: song.durationMs) : null,
      artUri: song.artworkUrl != null && song.artworkUrl!.isNotEmpty
          ? Uri.tryParse(song.artworkUrl!)
          : null,
    ));

    // Retry recoverable stream errors (and attempt stream URL refresh for expired URLs)
    const maxAttempts = 3;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        if (song.localFilePath != null && song.localFilePath!.isNotEmpty && !kIsWeb) {
          activeQualityLabel.value = 'Offline Original File';
          await _player.setFilePath(song.localFilePath!, initialPosition: startAt);
        } else {
          final resolved = song.resolveStreamForQuality(_preferredQuality);
          if (resolved == null || resolved.url.isEmpty) {
            errorNotifier.value = 'No playable stream URL available for this track.';
            return;
          }
          activeQualityLabel.value = resolved.label;
          await _player.setUrl(resolved.url, initialPosition: startAt);
        }
        await _player.play();
        await localDb.savePlaybackCheckpoint(song, startAt);
        onTrackPlayed?.call(song, Duration.zero, false);
        return;
      } catch (e) {
        debugPrint('Playback attempt $attempt/$maxAttempts failed for ${song.title}: $e');
        if (attempt < maxAttempts) {
          // Attempt fresh authorized URL lookup on retry 2
          if (attempt == 1 && onRefreshStreamUrl != null) {
            try {
              final refreshed = await onRefreshStreamUrl!(song.id);
              if (refreshed != null && refreshed.streamUrl != null) {
                song = refreshed;
                _queue[_currentIndex] = refreshed;
                currentSong.value = refreshed;
              }
            } catch (_) {}
          }
          await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
        } else {
          errorNotifier.value =
              'Unable to play audio stream after $maxAttempts attempts. Check connection or try an offline track.';
        }
      }
    }
  }

  Future<void> _handleTrackCompleted() async {
    if (_repeatMode == RaagaRepeatMode.one) {
      await seek(Duration.zero);
      await play();
      return;
    }
    if (_currentIndex < _queue.length - 1 || _repeatMode == RaagaRepeatMode.all || _shuffle) {
      await skipToNext();
    }
  }

  @override
  Future<void> play() async {
    if (_player.audioSource == null && currentSong.value != null) {
      await _loadAndPlayCurrent(startAt: positionNotifier.value);
      return;
    }
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    final song = currentSong.value;
    if (song != null) await localDb.savePlaybackCheckpoint(song, positionNotifier.value);
    await _player.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_queue.isEmpty) return;
    if (_shuffle && _queue.length > 1) {
      _currentIndex = (_currentIndex + 1 + DateTime.now().millisecond % (_queue.length - 1)) % _queue.length;
    } else {
      _currentIndex = (_currentIndex + 1) % _queue.length;
    }
    await _loadAndPlayCurrent();
  }

  @override
  Future<void> skipToPrevious() async {
    if (_queue.isEmpty) return;
    if (positionNotifier.value.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    _currentIndex = (_currentIndex - 1 + _queue.length) % _queue.length;
    await _loadAndPlayCurrent();
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    shuffleNotifier.value = _shuffle;
  }

  void cycleRepeatMode() {
    _repeatMode = RaagaRepeatMode.values[(_repeatMode.index + 1) % RaagaRepeatMode.values.length];
    repeatNotifier.value = _repeatMode;
  }

  Future<void> setVolume(double volume) async {
    final v = volume.clamp(0.0, 1.0);
    volumeNotifier.value = v;
    await _player.setVolume(v);
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
    _checkpointTimer?.cancel();
    _sleepTimer?.cancel();
    await _player.dispose();
    return super.onTaskRemoved();
  }
}
