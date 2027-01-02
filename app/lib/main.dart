import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'screens/explore_screen.dart';
import 'screens/home_screen.dart';
import 'screens/library_screen.dart';
import 'screens/player_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/radio_screen.dart';
import 'services/api_client.dart';
import 'services/audio_player_service.dart';
import 'services/download_manager.dart';
import 'services/local_db_service.dart';
import 'state/app_state.dart';
import 'theme/raaga_theme.dart';
import 'widgets/floating_dock.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Edge-to-edge mobile bars matching SWARAA's light yellow & black theme
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  final localDb = LocalDbService();
  await localDb.init();
  final api = ApiClient();
  final downloads = DownloadManager(localDb: localDb);

  RaagaAudioHandler audioHandler;
  if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
    audioHandler = await AudioService.init(
      builder: () => RaagaAudioHandler(
        localDb: localDb,
        onTrackPlayed: (song, played, completed) {
          api.recordPlay(song.id, durationPlayedMs: played.inMilliseconds, completed: completed);
        },
        onRefreshStreamUrl: (songId) => api.getSong(songId),
      ),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.swaraa.music.playback',
        androidNotificationChannelName: 'SWARAA Playback',
        androidNotificationChannelDescription: 'Lock-screen and background music controls for SWARAA',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidResumeOnClick: true,
      ),
    );
  } else {
    audioHandler = RaagaAudioHandler(
      localDb: localDb,
      onTrackPlayed: (song, played, completed) {
        api.recordPlay(song.id, durationPlayedMs: played.inMilliseconds, completed: completed);
      },
      onRefreshStreamUrl: (songId) => api.getSong(songId),
    );
  }

  final appState = AppState(
    api: api,
    localDb: localDb,
    downloads: downloads,
    audio: audioHandler,
  );
  await appState.bootstrap();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: appState),
        ChangeNotifierProvider.value(value: downloads),
      ],
      child: const RaagaApp(),
    ),
  );
}

class RaagaApp extends StatelessWidget {
  const RaagaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: state.appName,
      debugShowCheckedModeBanner: false,
      theme: RaagaTheme.lightTheme(),
      darkTheme: RaagaTheme.darkTheme(),
      themeMode: state.themeMode,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        // Clamp extreme system font scaling so cards/dock stay crisp on every mobile screen
        final clampedScaler = mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.18);
        return MediaQuery(
          data: mq.copyWith(textScaler: clampedScaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const RaagaShell(),
    );
  }
}

class RaagaShell extends StatefulWidget {
  const RaagaShell({super.key});

  @override
  State<RaagaShell> createState() => _RaagaShellState();
}

class _RaagaShellState extends State<RaagaShell> {
  final ValueNotifier<int> _tabIndex = ValueNotifier<int>(0);
  final GlobalKey<NavigatorState> _innerNavKey = GlobalKey<NavigatorState>();

  void _selectTab(int i) {
    _innerNavKey.currentState?.popUntil((route) => route.isFirst);
    _tabIndex.value = i;
  }

  @override
  void dispose() {
    _tabIndex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        onOpenProfile: () => _selectTab(4),
        onOpenExplore: () => _selectTab(1),
      ),
      const ExploreScreen(),
      const RadioScreen(),
      const LibraryScreen(),
      const ProfileScreen(),
    ];

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.space): const _TogglePlayIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true): const _NextTrackIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true): const _PrevTrackIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _TogglePlayIntent: CallbackAction<_TogglePlayIntent>(
            onInvoke: (_) {
              final focused = FocusManager.instance.primaryFocus;
              final isEditing = focused?.context?.widget is EditableText;
              if (isEditing) return null;
              final audio = context.read<AppState>().audio;
              if (audio.isPlayingNotifier.value) {
                audio.pause();
              } else {
                audio.play();
              }
              return null;
            },
          ),
          _NextTrackIntent: CallbackAction<_NextTrackIntent>(
            onInvoke: (_) {
              context.read<AppState>().audio.skipToNext();
              return null;
            },
          ),
          _PrevTrackIntent: CallbackAction<_PrevTrackIntent>(
            onInvoke: (_) {
              context.read<AppState>().audio.skipToPrevious();
              return null;
            },
          ),
        },
        child: Scaffold(
          extendBody: true,
          body: Stack(
            children: [
              // Nested Navigator keeps the Black & Light Yellow floating bottom dock
              // permanently visible across EVERY screen (including sub-pages & player)!
              Navigator(
                key: _innerNavKey,
                onGenerateRoute: (_) => MaterialPageRoute(
                  builder: (_) => ValueListenableBuilder<int>(
                    valueListenable: _tabIndex,
                    builder: (_, activeIndex, __) => AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      child: KeyedSubtree(
                        key: ValueKey(activeIndex),
                        child: screens[activeIndex],
                      ),
                    ),
                  ),
                ),
              ),
              // Persistent Floating Mini-Player + Black & Light Yellow Capsule Dock
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RaagaMiniPlayer(
                        onExpand: () => Navigator.of(context).push(
                          PageRouteBuilder(
                            pageBuilder: (_, __, ___) => const PlayerScreen(),
                            transitionsBuilder: (_, anim, __, child) => SlideTransition(
                              position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                                  .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: _tabIndex,
                        builder: (_, activeIndex, __) => RaagaFloatingDock(
                          currentIndex: activeIndex,
                          onTap: _selectTab,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TogglePlayIntent extends Intent {
  const _TogglePlayIntent();
}

class _NextTrackIntent extends Intent {
  const _NextTrackIntent();
}

class _PrevTrackIntent extends Intent {
  const _PrevTrackIntent();
}
