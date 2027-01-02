import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';
import 'artist_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'youtube_embed_screen.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenExplore;

  const HomeScreen({super.key, required this.onOpenProfile, required this.onOpenExplore});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return AmbientGlowBackdrop(
      topAccent: RaagaColors.burgundy,
      child: RefreshIndicator(
        color: RaagaColors.saffron,
        backgroundColor: RaagaColors.plumElevated,
        onRefresh: () => state.refreshOnlineCatalog(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(context, state)),
            SliverToBoxAdapter(child: _buildQuickVibeChips(context)),
            if (state.isOffline || !state.isBackendConnected)
              SliverToBoxAdapter(child: _buildStatusBanner(context, state)),
            if (state.featuredSong != null)
              SliverToBoxAdapter(child: _buildFeaturedHero(context, state, state.featuredSong!))
            else
              SliverToBoxAdapter(child: _buildWelcomeHero(context, state)),
            if (state.recentlyPlayed.isNotEmpty) ...[
              const SliverToBoxAdapter(
                child: SectionHeader(title: 'Recently Played'),
              ),
              SliverToBoxAdapter(child: _buildSongCarousel(context, state, state.recentlyPlayed)),
            ],
            if (state.recommended.isNotEmpty) ...[
              const SliverToBoxAdapter(
                child: SectionHeader(title: 'Recommended For You'),
              ),
              SliverToBoxAdapter(child: _buildSongCarousel(context, state, state.recommended)),
            ],
            if (state.topSingers.isNotEmpty) ...[
              const SliverToBoxAdapter(
                child: SectionHeader(title: 'Top Telugu Singers'),
              ),
              SliverToBoxAdapter(child: _buildArtistStrip(context, state.topSingers, RaagaColors.saffron)),
            ],
            if (state.musicDirectors.isNotEmpty) ...[
              const SliverToBoxAdapter(
                child: SectionHeader(title: 'Popular Music Directors'),
              ),
              SliverToBoxAdapter(child: _buildArtistStrip(context, state.musicDirectors, RaagaColors.obsidian)),
            ],
            // All curated Telugu Discover sections
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final section = state.sections[index];
                  if (section.id == 'top_singers' || section.id == 'music_directors') {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: section.title,
                        onSeeAll: onOpenExplore,
                      ),
                      if (section.songs.isNotEmpty)
                        _buildSongCarousel(context, state, section.songs)
                      else
                        _buildSectionFetchCard(context, state, section),
                    ],
                  );
                },
                childCount: state.sections.length,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 170)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppState state) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 10),
        child: Row(
          children: [
            const RaagaLogoMark(size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.appName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          letterSpacing: 1.8,
                          fontSize: 19,
                        ),
                  ),
                  Text(
                    '${_greeting()} • Personal Telugu Music',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: RaagaColors.lightMuted, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Surprise Me',
              icon: const Icon(Icons.casino_rounded),
              onPressed: () {
                final pool = state.sections.expand((s) => s.songs).toList();
                if (pool.isEmpty) return;
                pool.shuffle();
                _openOrPlay(context, state, pool.first, pool.take(25).toList());
              },
            ),
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
            ),
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
            GestureDetector(
              onTap: onOpenProfile,
              child: Container(
                margin: const EdgeInsets.only(right: 6, left: 2),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RaagaColors.amethystGradient,
                  border: Border.all(color: RaagaColors.saffron.withValues(alpha: 0.6)),
                ),
                child: const Icon(Icons.person_rounded, size: 18, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickVibeChips(BuildContext context) {
    const vibes = [
      ('Trending', 'latest telugu hit songs'),
      ('Melody', 'telugu melody songs'),
      ('Mass Beats', 'telugu mass dance songs'),
      ('Romantic', 'romantic telugu love songs'),
      ('90s Hits', '90s telugu melody songs'),
      ('Devotional', 'telugu devotional songs'),
      ('Soundtracks', 'baahubali sita ramam pushpa telugu'),
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        scrollDirection: Axis.horizontal,
        itemCount: vibes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (label, query) = vibes[i];
          return ActionChip(
            backgroundColor: i.isEven ? RaagaColors.obsidian : RaagaColors.saffron,
            label: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: i.isEven ? RaagaColors.amberGlow : RaagaColors.midnight,
              ),
            ),
            side: BorderSide(
              color: i.isEven ? RaagaColors.amberGlow.withValues(alpha: 0.35) : Colors.transparent,
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: query)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusBanner(BuildContext context, AppState state) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 4, 18, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: RaagaColors.warning.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RaagaColors.warning.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: RaagaColors.warning, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              state.isOffline
                  ? 'Offline mode — playing your downloaded tracks.'
                  : 'Backend server unreachable at ${state.api.baseUrl}. Start backend or update URL in Settings.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: RaagaColors.ivory),
            ),
          ),
          TextButton(
            onPressed: state.loadHome,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeHero(BuildContext context, AppState state) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 6),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: RaagaColors.heroBackdrop,
        border: Border.all(color: RaagaColors.hairlineDark),
        boxShadow: [
          BoxShadow(
            color: RaagaColors.burgundy.withValues(alpha: 0.48),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: RaagaColors.saffron.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'AUTHORIZED TELUGU CATALOG',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: RaagaColors.amberGlow, letterSpacing: 1.1),
            ),
          ),
          const SizedBox(height: 14),
          Text('Your Personal\nTelugu Cinema Stage', style: Theme.of(context).textTheme.headlineLarge?.copyWith(color: RaagaColors.ivory)),
          const SizedBox(height: 6),
          const Text(
            'Stream, discover & organize your favorite Telugu soundtracks',
            style: TextStyle(color: RaagaColors.amberGlow, fontSize: 13.5),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RaagaColors.saffron,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () => state.refreshOnlineCatalog(),
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: Text(state.isLoadingHome ? 'Loading...' : 'Load Live Telugu Music'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: RaagaColors.ivory,
                  side: const BorderSide(color: RaagaColors.hairlineDark),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
                icon: const Icon(Icons.search_rounded, size: 18),
                label: const Text('Search'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedHero(BuildContext context, AppState state, Song song) {
    final screenW = MediaQuery.of(context).size.width;
    final artSize = screenW < 380 ? 96.0 : 124.0;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      padding: EdgeInsets.all(screenW < 380 ? 14 : 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: RaagaColors.heroBackdrop,
        border: Border.all(color: RaagaColors.hairlineDark),
        boxShadow: [
          BoxShadow(
            color: RaagaColors.burgundy.withValues(alpha: 0.48),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Row(
        children: [
          RaagaArtwork(url: song.artworkUrl, size: artSize, radius: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlaybackBadge(song: song),
                const SizedBox(height: 8),
                Text(
                  song.movieName ?? song.albumName ?? 'Featured Soundtrack',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: RaagaColors.amberGlow, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  song.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20, height: 1.15, color: RaagaColors.ivory),
                ),
                const SizedBox(height: 4),
                Text(
                  song.singersDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: RaagaColors.mutedRose, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RaagaColors.saffron,
                        foregroundColor: RaagaColors.midnight,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () => _openOrPlay(context, state, song, state.recommended),
                      icon: Icon(song.canPlayInApp ? Icons.play_arrow_rounded : Icons.open_in_new_rounded, size: 18),
                      label: Text(song.canPlayInApp ? 'Play' : 'Open'),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.12)),
                      tooltip: 'Shuffle Recommended',
                      onPressed: () {
                        final shuffled = List<Song>.from(state.recommended)..shuffle();
                        if (shuffled.isNotEmpty) state.playSong(shuffled.first, queue: shuffled);
                      },
                      icon: const Icon(Icons.shuffle_rounded, color: Colors.white, size: 20),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSongCarousel(BuildContext context, AppState state, List<Song> songs) {
    return SizedBox(
      height: 234,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: songs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final song = songs[index];
          return RaagaSongCard(
            song: song,
            onTap: () => _openOrPlay(context, state, song, songs),
            onMore: () => showSongOptionsSheet(context, song),
          );
        },
      ),
    );
  }

  Widget _buildArtistStrip(BuildContext context, List<ArtistSummary> artists, Color accent) {
    return SizedBox(
      height: 126,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: artists.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final artist = artists[index];
          return GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ArtistScreen(artistName: artist.name)),
            ),
            child: SizedBox(
              width: 92,
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index.isEven ? RaagaColors.obsidian : RaagaColors.saffron,
                      border: Border.all(
                        color: index.isEven ? RaagaColors.amberGlow : RaagaColors.lightText.withValues(alpha: 0.2),
                        width: 1.4,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        artist.name.characters.first.toUpperCase(),
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: index.isEven ? RaagaColors.amberGlow : RaagaColors.midnight,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    artist.name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionFetchCard(BuildContext context, AppState state, MusicSection section) {
    final accent = parseHexColor(section.accentColor);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: RaagaColors.cardGradient(accent),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Fetch authorized online tracks for ${section.title}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: accent),
            onPressed: () => state.refreshOnlineCatalog(categoryIds: [section.id]),
            child: const Text('Load'),
          ),
        ],
      ),
    );
  }

  Future<void> _openOrPlay(BuildContext context, AppState state, Song song, List<Song> queue) async {
    if (song.isFullLength) {
      await state.playSong(song, queue: queue);
    } else if (song.providerId == 'youtube_meta' || song.isPreviewOnly) {
      await state.audio.pause();
      if (!context.mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => YouTubeEmbedScreen(song: song, queue: queue)),
      );
    } else if (song.officialUrl != null && song.officialUrl!.isNotEmpty) {
      await launchUrl(Uri.parse(song.officialUrl!), mode: LaunchMode.externalApplication);
    } else {
      showSongOptionsSheet(context, song);
    }
  }
}
