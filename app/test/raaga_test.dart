import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raaga_app/models/models.dart';
import 'package:raaga_app/theme/raaga_theme.dart';
import 'package:raaga_app/widgets/raaga_widgets.dart';

void main() {
  group('RAAGA Song Model & Playback Rights', () {
    test('parses authorized full stream song correctly', () {
      final song = Song.fromJson({
        'id': 'ia_test_1',
        'title': 'Hariyavathaarame',
        'titleTelugu': 'హరియవతారమే',
        'singers': ['Annamacharya Ensemble'],
        'providerId': 'internet_archive',
        'playbackMode': 'full_stream',
        'streamUrl': 'https://archive.org/download/test/audio.mp3',
        'isDownloadable': true,
      });

      expect(song.canPlayInApp, true);
      expect(song.isDownloadable, true);
      expect(song.playbackBadge, 'Full Audio');
      expect(song.singersDisplay, 'Annamacharya Ensemble');
    });

    test('flags YouTube metadata-only tracks as external_only and non-downloadable', () {
      final song = Song.fromJson({
        'id': 'yt_abc123',
        'title': 'Naatu Naatu',
        'providerId': 'youtube_meta',
        'playbackMode': 'external_only',
        'officialUrl': 'https://www.youtube.com/watch?v=abc123',
        'isDownloadable': false,
      });

      expect(song.canPlayInApp, false);
      expect(song.isDownloadable, false);
      expect(song.playbackBadge, 'Open Official');
    });

    test('formats track durations accurately', () {
      expect(formatDuration(const Duration(seconds: 125)), '02:05');
      expect(formatDuration(const Duration(hours: 1, minutes: 3, seconds: 9)), '1:03:09');
    });
  });

  group('RAAGA Design System Widgets', () {
    testWidgets('renders RaagaSongCard with English & Telugu titles and badge', (tester) async {
      const song = Song(
        id: 's1',
        dedupKey: 'k1',
        title: 'Butta Bomma',
        titleTelugu: 'బుట్ట బొమ్మ',
        movieName: 'Ala Vaikunthapurramuloo',
        singers: ['Armaan Malik'],
        providerId: 'itunes',
        playbackMode: PlaybackMode.preview30s,
        streamUrl: 'https://example.com/preview.m4a',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: RaagaTheme.darkTheme(),
          home: Scaffold(
            body: Center(
              child: RaagaSongCard(song: song, onTap: () {}, onMore: () {}),
            ),
          ),
        ),
      );

      expect(find.text('Butta Bomma'), findsOneWidget);
      expect(find.text('బుట్ట బొమ్మ'), findsOneWidget);
      expect(find.text('30s Preview'), findsOneWidget);
    });
  });
}
