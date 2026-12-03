import 'package:flutter/material.dart';

import '../../../core/services/kitsune_services.dart';
import '../../../core/widgets/kitsune_image.dart';
import '../../explore/data/anizen_api.dart';
import '../../detail/presentation/detail_screen.dart';
import '../../library/data/library_repository.dart';
import '../../notification/presentation/notification_screen.dart';
import '../../player/presentation/player_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.username = '',
    this.onExplore,
    this.onProfile,
    this.api,
    this.reloadToken = 0,
  });

  final String username;
  final VoidCallback? onExplore;
  final VoidCallback? onProfile;
  final AnizenApi? api;

  /// Incremented by the shell whenever Beranda is opened so continue-watching
  /// stays in sync after a new episode is watched.
  final int reloadToken;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final bool _ownsApi = widget.api == null;
  late final AnizenApi _api = widget.api ?? AnizenApi();
  late Future<AnizenHomeData> _home = _api.home();
  LibraryRepository? _library;
  List<WatchHistoryItem> _history = const [];
  String? _resumingId;
  int _spotlightIndex = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final library = KitsuneScope.maybeOf(context)?.library;
    if (library != null && library != _library) {
      _library = library;
      _loadHistory();
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadToken != widget.reloadToken) _loadHistory();
  }

  Future<void> _loadHistory() async {
    final library = _library;
    if (library == null) return;
    try {
      final items = await library.loadHistory();
      if (!mounted) return;
      setState(() => _history = items.take(8).toList(growable: false));
    } catch (_) {
      // Continue-watching is best-effort; home content still works.
    }
  }

  Future<void> _resume(WatchHistoryItem item) async {
    if (_resumingId != null) return;
    setState(() => _resumingId = item.animeId);
    try {
      final detail = await _api.info(item.animeId);
      if (!mounted) return;
      final episodes = detail.episodes;
      final match = episodes.indexWhere(
        (episode) => episode.episodeNumber == item.episodeNumber,
      );
      final episode =
          episodes.isEmpty ? null : episodes[match >= 0 ? match : 0];
      if (episode == null) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DetailScreen(anime: item.toAnimeItem(), api: _api),
          ),
        );
      } else {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PlayerScreen(
              detail: detail,
              episode: episode,
              api: _api,
            ),
          ),
        );
      }
      if (!mounted) return;
      await _loadHistory();
    } catch (_) {
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DetailScreen(anime: item.toAnimeItem(), api: _api),
        ),
      );
    } finally {
      if (mounted) setState(() => _resumingId = null);
    }
  }

  @override
  void dispose() {
    if (_ownsApi) _api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0C0A12),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              setState(() => _home = _api.home());
              await _loadHistory();
            },
            child: CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(children: [
                      Expanded(
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Konnichiwa,',
                              style: TextStyle(
                                  color: Color(0xFFA59AAF), fontSize: 14)),
                          const SizedBox(height: 3),
                          Text(
                              widget.username.isEmpty
                                  ? 'Teman Anime'
                                  : widget.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800)),
                        ],
                      )),
                      _circleButton(context, Icons.notifications_none_rounded,
                          'Notifikasi'),
                      const SizedBox(width: 10),
                      _profileAvatar(context, widget.onProfile),
                    ]),
                    const SizedBox(height: 22),
                    _searchAction(context, widget.onExplore),
                    if (_history.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _continueWatching(context),
                    ],
                    const SizedBox(height: 22),
                    FutureBuilder<AnizenHomeData>(
                      future: _home,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const SizedBox(
                              height: 205,
                              child:
                                  Center(child: CircularProgressIndicator()));
                        }
                        if (snapshot.hasError || snapshot.data == null) {
                          return _apiMessage('Beranda gagal dimuat.',
                              onRetry: () =>
                                  setState(() => _home = _api.home()));
                        }
                        final data = snapshot.data!;
                        return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (data.spotlights.isNotEmpty)
                                _spotlightCarousel(context, data.spotlights),
                              const SizedBox(height: 26),
                              _remoteSection(
                                  context, 'Sedang Trending', data.trending,
                                  onExplore: widget.onExplore),
                              const SizedBox(height: 24),
                              _remoteSection(context, 'Populer', data.popular,
                                  onExplore: widget.onExplore),
                            ]);
                      },
                    ),
                    const SizedBox(height: 20),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _continueWatching(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
              child: Text('Lanjut Tontonan',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
            ),
            Text('${_history.length} judul',
                style: const TextStyle(color: Color(0xFFA59AAF), fontSize: 11)),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            height: 226,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _history.length,
              separatorBuilder: (_, __) => const SizedBox(width: 11),
              itemBuilder: (context, index) => _continueCard(_history[index]),
            ),
          ),
        ],
      );

  Widget _continueCard(WatchHistoryItem item) {
    final resuming = _resumingId == item.animeId;
    return SizedBox(
      width: 128,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('continue-${item.animeId}'),
          borderRadius: BorderRadius.circular(14),
          onTap: resuming ? null : () => _resume(item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 164,
                  child: Stack(fit: StackFit.expand, children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF8E5AA8),
                            Color(0xFF5A4A93),
                            Color(0xFF2C2846),
                          ],
                        ),
                      ),
                    ),
                    KitsuneImage(url: item.poster),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x99000000)],
                        ),
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .34),
                          shape: BoxShape.circle,
                        ),
                        child: resuming
                            ? const Padding(
                                padding: EdgeInsets.all(8),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.play_arrow_rounded,
                                color: Colors.white, size: 24),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xCCF178A7),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text('Eps ${item.episodeNumber}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              Text(item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text('Lanjut • ${item.subtitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(color: Color(0xFFA59AAF), fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _spotlightCarousel(BuildContext context, List<AnimeItem> items) {
    if (items.length == 1) return _spotlight(context, items.first);
    final active = _spotlightIndex.clamp(0, items.length - 1);
    return Column(
      children: [
        SizedBox(
          height: 205,
          child: PageView.builder(
            itemCount: items.length,
            onPageChanged: (index) => setState(() => _spotlightIndex = index),
            itemBuilder: (context, index) => _spotlight(context, items[index]),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == active
                      ? const Color(0xFFF178A7)
                      : const Color(0xFF393044),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _spotlight(BuildContext context, AnimeItem anime) => InkWell(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => DetailScreen(anime: anime, api: _api))),
        borderRadius: BorderRadius.circular(23),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: SizedBox(
            height: 205,
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: Color(0xFF443B8B)),
              if (anime.poster != null) KitsuneImage(url: anime.poster),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x44000000), Color(0xCC000000)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('SPOTLIGHT',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2)),
                    const Spacer(),
                    Text(anime.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            height: 1.12,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 7),
                    Text(
                        '${anime.genres.take(2).join(' • ')}${anime.score == null ? '' : ' • ${anime.score}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 12),
                    const Icon(Icons.play_circle_fill_rounded,
                        color: Colors.white, size: 34),
                  ],
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _remoteSection(
      BuildContext context, String title, List<AnimeItem> items,
      {VoidCallback? onExplore}) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(title, onSeeAll: onExplore),
        const SizedBox(height: 12),
        SizedBox(
          height: 212,
          child: ListView.separated(
            key: ValueKey('home-${title.toLowerCase().replaceAll(' ', '-')}'),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final anime = items[index];
              return SizedBox(
                width: 112,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => DetailScreen(anime: anime, api: _api)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 112,
                            child: anime.poster == null
                                ? const ColoredBox(
                                    color: Color(0xFF211A2D),
                                    child: Icon(Icons.movie_outlined,
                                        color: Colors.white54),
                                  )
                                : KitsuneImage(
                                    url: anime.poster,
                                    fallback: const ColoredBox(
                                      color: Color(0xFF211A2D),
                                      child: Icon(Icons.broken_image_outlined,
                                          color: Colors.white54),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        anime.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _apiMessage(String message, {VoidCallback? onRetry}) => Container(
        height: 125,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: const Color(0xFF1A1525),
            borderRadius: BorderRadius.circular(18)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(message, style: const TextStyle(color: Color(0xFFA59AAF))),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ]),
      );

  static Widget _heading(String title, {VoidCallback? onSeeAll}) =>
      Row(children: [
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800))),
        InkWell(
          onTap: onSeeAll,
          borderRadius: BorderRadius.circular(8),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Text('Lihat semua',
                style: TextStyle(
                    color: Color(0xFFF178A7),
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
        ),
      ]);

  static Widget _circleButton(
          BuildContext context, IconData icon, String label) =>
      Material(
        color: const Color(0xFF1A1525),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            if (label == 'Notifikasi') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationScreen()),
              );
            }
          },
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, color: Colors.white70, size: 21),
          ),
        ),
      );

  static Widget _searchAction(BuildContext context, VoidCallback? onExplore) =>
      InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onExplore ?? () => Navigator.pushNamed(context, '/explore'),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
              color: const Color(0xFF1A1525),
              borderRadius: BorderRadius.circular(16)),
          child: const Row(children: [
            Icon(Icons.search_rounded, color: Color(0xFFA59AAF)),
            SizedBox(width: 10),
            Text('Cari anime, studio, genre...',
                style: TextStyle(color: Color(0xFFA59AAF), fontSize: 13))
          ]),
        ),
      );

  static Widget _profileAvatar(BuildContext context, VoidCallback? onProfile) =>
      InkWell(
        customBorder: const CircleBorder(),
        onTap: onProfile ?? () => Navigator.pushNamed(context, '/profile'),
        child: Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                  colors: [Color(0xFFF078A5), Color(0xFF8757C8)])),
          child: const Icon(Icons.person_outline_rounded, color: Colors.white),
        ),
      );
}
