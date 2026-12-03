import 'package:flutter/material.dart';

import '../../../core/services/kitsune_services.dart';
import '../../../core/widgets/kitsune_image.dart';
import '../../detail/presentation/detail_screen.dart';
import '../../explore/data/anizen_api.dart';
import '../../player/presentation/player_screen.dart';
import '../data/library_repository.dart';

const _bg = Color(0xFF0D0B13);
const _surface = Color(0xFF1D1726);
const _muted = Color(0xFFA69BAF);
const _pink = Color(0xFFF178A7);

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.initialTab = 0, this.api});

  final int initialTab;
  final AnizenApi? api;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late int _tab = widget.initialTab.clamp(0, 2);
  late final bool _ownsApi = widget.api == null;
  late final AnizenApi _api = widget.api ?? AnizenApi();
  LibraryRepository? _library;
  bool _libraryAttached = false;

  AnimeItem? _randomAnime;
  bool _randomLoading = true;
  String? _randomError;

  List<FavoriteAnime> _favorites = const [];
  List<WatchHistoryItem> _history = const [];
  bool _favoritesLoading = true;
  bool _historyLoading = true;
  String? _favoritesError;
  String? _historyError;
  String? _resumingHistoryId;

  @override
  void initState() {
    super.initState();
    _loadRandomAnime();
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _selectTab(widget.initialTab.clamp(0, 2));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_libraryAttached) return;
    _libraryAttached = true;
    _library = KitsuneScope.of(context).library;
    _loadLibrary();
  }

  @override
  void dispose() {
    if (_ownsApi) _api.close();
    super.dispose();
  }

  Future<void> _loadLibrary() async {
    final library = _library;
    if (library == null) return;
    setState(() {
      _favoritesLoading = true;
      _historyLoading = true;
      _favoritesError = null;
      _historyError = null;
    });
    try {
      final favorites = await library.loadFavorites();
      if (!mounted) return;
      setState(() {
        _favorites = favorites;
        _favoritesLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _favoritesLoading = false;
        _favoritesError = '$error';
      });
    }
    try {
      final history = await library.loadHistory();
      if (!mounted) return;
      setState(() {
        _history = history;
        _historyLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _historyLoading = false;
        _historyError = '$error';
      });
    }
  }

  Future<void> _reloadFavorites() async {
    final library = _library;
    if (library == null) return;
    setState(() {
      _favoritesLoading = true;
      _favoritesError = null;
    });
    try {
      final favorites = await library.loadFavorites();
      if (!mounted) return;
      setState(() {
        _favorites = favorites;
        _favoritesLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _favoritesLoading = false;
        _favoritesError = '$error';
      });
    }
  }

  Future<void> _reloadHistory() async {
    final library = _library;
    if (library == null) return;
    setState(() {
      _historyLoading = true;
      _historyError = null;
    });
    try {
      final history = await library.loadHistory();
      if (!mounted) return;
      setState(() {
        _history = history;
        _historyLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _historyLoading = false;
        _historyError = '$error';
      });
    }
  }

  void _selectTab(int index) {
    if (_tab == index) return;
    setState(() => _tab = index);
    if (index == 0) _reloadFavorites();
    if (index == 1) _reloadHistory();
  }

  Future<void> _removeFavorite(FavoriteAnime favorite) async {
    final library = _library;
    if (library == null) return;
    final previous = _favorites;
    setState(() {
      _favorites = previous
          .where((item) => item.animeId != favorite.animeId)
          .toList(growable: false);
    });
    try {
      await library.removeFavorite(favorite.animeId);
    } catch (error) {
      if (!mounted) return;
      setState(() => _favorites = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus favorit: $error')),
      );
    }
  }

  Future<void> _removeHistory(WatchHistoryItem item) async {
    final library = _library;
    if (library == null) return;
    final previous = _history;
    setState(() {
      _history = previous
          .where((entry) => entry.animeId != item.animeId)
          .toList(growable: false);
    });
    try {
      await library.removeHistory(item.animeId);
    } catch (error) {
      if (!mounted) return;
      setState(() => _history = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus riwayat: $error')),
      );
    }
  }

  Future<void> _clearHistory() async {
    final library = _library;
    if (library == null) return;
    final previous = _history;
    setState(() => _history = const []);
    try {
      await library.clearHistory();
    } catch (error) {
      if (!mounted) return;
      setState(() => _history = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus riwayat: $error')),
      );
    }
  }

  Future<void> _openAnime(AnimeItem anime) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailScreen(anime: anime, api: _api),
      ),
    );
    if (!mounted) return;
    _reloadFavorites();
  }

  /// Opens the player at the last watched episode. Falls back to the detail
  /// screen when the anime is no longer available from the API.
  Future<void> _resumeHistory(WatchHistoryItem item) async {
    if (_resumingHistoryId != null) return;
    setState(() => _resumingHistoryId = item.animeId);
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
        await _openAnime(item.toAnimeItem());
        return;
      }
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
      if (!mounted) return;
      await _loadLibrary();
    } catch (_) {
      if (!mounted) return;
      await _openAnime(item.toAnimeItem());
    } finally {
      if (mounted) setState(() => _resumingHistoryId = null);
    }
  }

  Future<void> _loadRandomAnime() async {
    setState(() {
      _randomLoading = true;
      _randomError = null;
    });
    try {
      final anime = await _api.random();
      if (!mounted) return;
      setState(() {
        _randomAnime = anime;
        _randomLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _randomLoading = false;
        _randomError = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
          child: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          sliver: SliverList(
              delegate: SliverChildListDelegate([
            const Text('Koleksi',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.5)),
            const SizedBox(height: 20),
            _tabs(),
            const SizedBox(height: 17),
            if (_tab == 2) ...[
              _storageCard(),
              const SizedBox(height: 23),
              _downloadsView(),
            ] else ...[
              _sectionHeading(),
              const SizedBox(height: 15),
              if (_tab == 0) _favoritesView() else _historyList(),
            ],
          ])),
        ),
      ])),
    );
  }

  Widget _tabs() => Container(
        height: 46,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: _surface, borderRadius: BorderRadius.circular(15)),
        child: Row(children: [
          _tabItem('Favorit', 0),
          _tabItem('Riwayat', 1),
          _tabItem('Unduhan', 2),
        ]),
      );

  Widget _tabItem(String text, int index) {
    final selected = _tab == index;
    return Expanded(
        child: GestureDetector(
      onTap: () => _selectTab(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFFED699F), Color(0xFF8952B6)])
              : null,
        ),
        child: Text(text,
            style: TextStyle(
                color: selected ? Colors.white : _muted,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      ),
    ));
  }

  Widget _storageCard() => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: _surface, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Row(children: [
            const Expanded(
                child: Text('Penyimpanan Unduhan',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700))),
            const Text('0.0 GB / 8 GB',
                style: TextStyle(
                    color: _pink, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 13),
          ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: const LinearProgressIndicator(
                value: 0,
                minHeight: 5,
                backgroundColor: Color(0xFF393044),
                valueColor: AlwaysStoppedAnimation(_pink),
              )),
        ]),
      );

  Widget _downloadsView() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          const Icon(Icons.download_for_offline_outlined,
              color: _muted, size: 34),
          const SizedBox(height: 12),
          const Text('Belum ada unduhan',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text(
            'Server Anizen hanya menyediakan pemutar embed, bukan file video, '
            'jadi unduhan offline belum didukung. Gunakan favorit untuk '
            'menyimpan anime dan menontonnya saat online.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
          ),
        ]),
      );

  Widget _sectionHeading() => Row(children: [
        Expanded(
            child: Text(
                _tab == 0
                    ? 'Anime Favorit'
                    : _tab == 1
                        ? 'Riwayat Tontonan'
                        : 'Unduhan',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800))),
        if (_tab == 1 && _history.isNotEmpty)
          TextButton(
            onPressed: _clearHistory,
            style: TextButton.styleFrom(
                foregroundColor: _pink,
                padding: EdgeInsets.zero,
                minimumSize: Size.zero),
            child: const Text('Hapus Semua',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        if (_tab == 0 && _favorites.isNotEmpty)
          TextButton.icon(
            onPressed: _favoritesLoading ? null : _reloadFavorites,
            style: TextButton.styleFrom(
                foregroundColor: _pink,
                disabledForegroundColor: _muted,
                padding: EdgeInsets.zero,
                minimumSize: Size.zero),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Segarkan',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          )
        else if (_tab == 0)
          TextButton.icon(
            onPressed: _randomLoading ? null : _loadRandomAnime,
            style: TextButton.styleFrom(
                foregroundColor: _pink,
                disabledForegroundColor: _muted,
                padding: EdgeInsets.zero,
                minimumSize: Size.zero),
            icon: const Icon(Icons.casino_outlined, size: 16),
            label: const Text('Acak Lagi',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
      ]);

  Widget _historyList() {
    if (_historyLoading) {
      return _libraryLoading('Memuat riwayat tontonan...');
    }
    if (_historyError != null) {
      return _libraryError(_historyError!, _reloadHistory);
    }
    if (_history.isEmpty) return _emptyState();
    final rows = <Widget>[];
    String? previousDay;
    for (final item in _history) {
      final day = _dayLabel(item.watchedAt);
      if (day != previousDay) {
        rows.add(Padding(
          padding:
              EdgeInsets.only(top: previousDay == null ? 0 : 18, bottom: 9),
          child: Text(day,
              style: const TextStyle(
                  color: _muted, fontSize: 12, fontWeight: FontWeight.w600)),
        ));
        previousDay = day;
      }
      rows.add(_historyRow(item));
      rows.add(const SizedBox(height: 13));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  Widget _historyRow(WatchHistoryItem item) {
    final resuming = _resumingHistoryId == item.animeId;
    return SizedBox(
      height: 76,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('history-${item.animeId}'),
          borderRadius: BorderRadius.circular(12),
          onTap: resuming ? null : () => _resumeHistory(item),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                width: 112,
                height: 70,
                child: Stack(fit: StackFit.expand, children: [
                  _posterOrGradient(item.poster),
                  Center(
                    child: Container(
                      width: 29,
                      height: 29,
                      decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .28),
                          shape: BoxShape.circle),
                      child: resuming
                          ? const Padding(
                              padding: EdgeInsets.all(7),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.play_arrow_rounded,
                              color: Colors.white, size: 21),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Text(item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 11)),
                  const SizedBox(height: 4),
                  const Text('Ketuk untuk lanjut menonton',
                      style: TextStyle(color: _pink, fontSize: 9.5)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hapus ${item.title} dari riwayat',
              onPressed: () => _removeHistory(item),
              icon: const Icon(Icons.close_rounded, size: 18, color: _muted),
              visualDensity: VisualDensity.compact,
            ),
          ]),
        ),
      ),
    );
  }

  Widget _favoritesView() {
    if (_favoritesLoading) {
      return _libraryLoading('Memuat favorit dari Kitsune...');
    }
    if (_favoritesError != null) {
      return _libraryError(_favoritesError!, _reloadFavorites);
    }
    if (_favorites.isNotEmpty) return _favoritesGrid(_favorites);
    return _randomView();
  }

  Widget _randomView() {
    if (_randomLoading) {
      return _libraryLoading('Mengambil anime acak dari Anizen...');
    }
    if (_randomError != null) {
      return _libraryError(_randomError!, _loadRandomAnime);
    }
    final anime = _randomAnime;
    if (anime == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 44),
        child: Center(
          child: Text('Belum ada anime favorit.',
              style: TextStyle(color: _muted, fontSize: 12)),
        ),
      );
    }
    return _randomFavoriteCard(anime);
  }

  Widget _favoritesGrid(List<FavoriteAnime> items) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 11,
          mainAxisSpacing: 18,
          childAspectRatio: .57,
        ),
        itemBuilder: (context, index) => _favoriteCard(items[index]),
      );

  Widget _favoriteCard(FavoriteAnime item) {
    final subtitle = [
      if (item.type != null) item.type!,
      if (item.score != null) '★ ${item.score}',
    ].join('  •  ');
    return InkWell(
      key: ValueKey('favorite-${item.animeId}'),
      borderRadius: BorderRadius.circular(15),
      onTap: () => _openAnime(item.toAnimeItem()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: _posterOrGradient(item.poster),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: Material(
                  color: const Color(0xAA151019),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _removeFavorite(item),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child:
                          Icon(Icons.bookmark_rounded, color: _pink, size: 14),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 10)),
          ],
        ],
      ),
    );
  }

  Widget _posterOrGradient(String? poster) {
    const gradient = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFE86F9D),
          Color(0xFF7148A1),
          Color(0xFF3B376C),
        ],
      ),
    );
    final fallback = DecoratedBox(decoration: gradient);
    return KitsuneImage(url: poster, fallback: fallback);
  }

  Widget _libraryLoading(String message) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 46),
        child: Column(children: [
          const CircularProgressIndicator(color: _pink),
          const SizedBox(height: 14),
          Text(message, style: const TextStyle(color: _muted, fontSize: 12)),
        ]),
      );

  Widget _libraryError(String message, VoidCallback onRetry) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 34),
        child: Column(children: [
          const Icon(Icons.cloud_off_rounded, color: _muted, size: 30),
          const SizedBox(height: 10),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onRetry,
            child: const Text('Coba lagi', style: TextStyle(color: _pink)),
          ),
        ]),
      );

  static String _dayLabel(DateTime watchedAt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(watchedAt.year, watchedAt.month, watchedAt.day);
    final difference = today.difference(date).inDays;
    if (difference <= 0) return 'Hari Ini';
    if (difference == 1) return 'Kemarin';
    if (difference < 7) return '$difference hari lalu';
    return '${watchedAt.day}/${watchedAt.month}/${watchedAt.year}';
  }

  Widget _randomFavoriteCard(AnimeItem anime) {
    final subtitle = [
      if (anime.type != null) anime.type!,
      if (anime.genres.isNotEmpty) anime.genres.take(2).join(', '),
      if (anime.score != null) '★ ${anime.score}',
    ].join('  •  ');
    return InkWell(
      key: ValueKey('random-favorite-${anime.id}'),
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openAnime(anime),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(fit: StackFit.expand, children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFE86F9D),
                        Color(0xFF7148A1),
                        Color(0xFF3B376C),
                      ],
                    ),
                  ),
                ),
                if (anime.poster != null) KitsuneImage(url: anime.poster),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x22000000), Color(0xAA000000)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  bottom: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xCC1A1422),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.casino_outlined, color: _pink, size: 13),
                        SizedBox(width: 5),
                        Text('ANIME ACAK',
                            style: TextStyle(
                                color: _pink,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: .6)),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(anime.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800)),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(color: _muted, fontSize: 10)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                        colors: [Color(0xFFED699F), Color(0xFF8952B6)]),
                  ),
                  child: const Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 23),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 54),
        child: Column(children: [
          Icon(Icons.history_rounded, color: _muted, size: 30),
          SizedBox(height: 10),
          Text('Riwayat tontonanmu akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 12)),
        ]),
      );
}
