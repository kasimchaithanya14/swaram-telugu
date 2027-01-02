import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/raaga_theme.dart';

/// Non-web fallback that opens SWARAA's official YouTube embed page or YouTube app.
Widget buildOfficialYouTubeFrame({
  required String videoId,
  required String title,
  required String artist,
  required String apiBaseUrl,
}) {
  final embedPageUrl =
      '$apiBaseUrl/api/youtube/embed?v=${Uri.encodeQueryComponent(videoId)}&title=${Uri.encodeQueryComponent(title)}&artist=${Uri.encodeQueryComponent(artist)}';
  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: RaagaColors.heroBackdrop,
      border: Border.all(color: RaagaColors.hairlineDark),
    ),
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.play_circle_fill_rounded, size: 64, color: RaagaColors.saffron),
        const SizedBox(height: 12),
        const Text(
          'Official YouTube Full-Song Player',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: RaagaColors.ivory),
        ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: RaagaColors.saffron,
            foregroundColor: Colors.white,
          ),
          onPressed: () => launchUrl(Uri.parse(embedPageUrl), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new_rounded),
          label: const Text('Play Full Song'),
        ),
      ],
    ),
  );
}
