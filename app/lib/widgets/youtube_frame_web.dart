import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

final Set<String> _registeredViews = {};

/// Web implementation: renders YouTube's official embedded IFrame player directly inside SWARAA.
Widget buildOfficialYouTubeFrame({
  required String videoId,
  required String title,
  required String artist,
  required String apiBaseUrl,
}) {
  final viewType = 'swaraa-yt-embed-$videoId';
  if (!_registeredViews.contains(viewType)) {
    _registeredViews.add(viewType);
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final iframe = web.HTMLIFrameElement()
        ..src = 'https://www.youtube.com/embed/$videoId?autoplay=1&rel=0&modestbranding=1'
        ..title = title
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.borderRadius = '18px'
        ..allow =
            'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share'
        ..allowFullscreen = true;
      return iframe;
    });
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: HtmlElementView(viewType: viewType),
  );
}
