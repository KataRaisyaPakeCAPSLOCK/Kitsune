import 'package:flutter/material.dart';

import '../../../core/services/kitsune_preferences.dart';
import '../../../core/services/kitsune_services.dart';
import '../../../core/widgets/kitsune_image.dart';
import '../../auth/data/auth_service.dart';
import '../../explore/data/anizen_api.dart';
import '../../library/data/library_repository.dart';
import '../../player/presentation/player_screen.dart';
import '../data/comment_repository.dart';

const _bg = Color(0xFF100D16);
const _panel = Color(0xFF1D1725);
const _muted = Color(0xFFA49AAA);
const _pink = Color(0xFFF078A5);

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, this.anime, this.api});

  final AnimeItem? anime;
  final AnizenApi? api;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late final bool _ownsApi = widget.api == null;
  late final AnizenApi _api = widget.api ?? AnizenApi();
  late Future<AnimeDetail>? _detail =
      widget.anime == null ? null : _api.info(widget.anime!.id);

  LibraryRepository? _library;
  CommentRepository? _commentRepo;
  KitsuneAuth? _auth;
  KitsunePreferences? _prefs;
  bool _libraryAttached = false;
  bool _savingFavorite = false;

  final _commentController = TextEditingController();
  List<AnimeComment> _comments = const [];
  bool _commentsLoading = false;
  bool _commentSubmitting = false;
  String? _commentsError;

  bool _saved = false;
  bool _liked = false;
  int _tab = 0;
  int _visibleEpisodes = 24;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_libraryAttached) return;
    _libraryAttached = true;
    final services = KitsuneScope.maybeOf(context);
    _library = services?.library;
    _commentRepo = services?.comments;
    _auth = services?.auth;
    _prefs = services?.preferences;
    final animeId = widget.anime?.id;
    if (animeId != null && _prefs != null) {
      _liked = _prefs!.isLiked(animeId);
    }
    _loadFavoriteState();
    _loadComments();
  }

  Future<void> _loadFavoriteState() async {
    final library = _library;
    final anime = widget.anime;
    if (library == null || anime == null || anime.id.isEmpty) return;
    try {
      final saved = await library.isFavorite(anime.id);
      if (!mounted) return;
      setState(() => _saved = saved);
    } catch (_) {
      // A missing session simply keeps the bookmark empty.
    }
  }

  Future<void> _toggleFavorite(AnimeDetail detail) async {
    final library = _library;
    if (library == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masuk untuk menyimpan favorit.')),
      );
      return;
    }
    if (_savingFavorite) return;
    final wasSaved = _saved;
    setState(() {
      _saved = !wasSaved;
      _savingFavorite = true;
    });
    try {
      if (wasSaved) {
        await library.removeFavorite(detail.anime.id);
      } else {
        await library.addFavorite(detail.anime);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _saved = wasSaved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan favorit: $error')),
      );
    } finally {
      if (mounted) setState(() => _savingFavorite = false);
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    if (_ownsApi) _api.close();
    super.dispose();
  }

  Future<void> _loadComments() async {
    final repo = _commentRepo;
    final animeId = widget.anime?.id ?? '';
    if (repo == null || animeId.isEmpty) return;
    setState(() {
      _commentsLoading = true;
      _commentsError = null;
    });
    try {
      final items = await repo.loadComments(animeId);
      if (!mounted) return;
      setState(() {
        _comments = items;
        _commentsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _commentsLoading = false;
        _commentsError = '$error';
      });
    }
  }

  Future<void> _submitComment(AnimeDetail detail) async {
    final repo = _commentRepo;
    if (repo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masuk untuk menulis komentar.')),
      );
      return;
    }
    final text = _commentController.text.trim();
    if (text.isEmpty || _commentSubmitting) return;
    FocusScope.of(context).unfocus();
    setState(() => _commentSubmitting = true);
    try {
      final user = _auth?.currentUser;
      final created = await repo.addComment(
        animeId: detail.anime.id,
        body: text,
        username: user?.name ?? 'Pengguna Kitsune',
        userId: user?.id,
      );
      if (!mounted) return;
      _commentController.clear();
      setState(() {
        _comments = [created, ..._comments];
        _commentSubmitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _commentSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  Future<void> _deleteComment(AnimeComment comment) async {
    final repo = _commentRepo;
    if (repo == null) return;
    final previous = _comments;
    setState(() {
      _comments = previous
          .where((item) => item.id != comment.id)
          .toList(growable: false);
    });
    try {
      await repo.deleteComment(comment.id);
    } catch (error) {
      if (!mounted) return;
      setState(() => _comments = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  void _reload() {
    if (widget.anime == null) return;
    setState(() => _detail = _api.info(widget.anime!.id));
  }

  @override
  Widget build(BuildContext context) {
    if (_detail == null) {
      return Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          foregroundColor: Colors.white,
          title: const Text('Detail Anime'),
        ),
        body: const Center(
          child: Text('Anime tidak dipilih.', style: TextStyle(color: _muted)),
        ),
      );
    }
    return FutureBuilder<AnimeDetail>(
      future: _detail,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _loadingScaffold();
        }
        if (snapshot.hasError || snapshot.data == null) {
          return _errorScaffold(snapshot.error);
        }
        return _detailScaffold(snapshot.data!);
      },
    );
  }

  Widget _loadingScaffold() => Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 285,
              child: Stack(children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFE47A9E),
                          Color(0xFF985294),
                          Color(0xFF32366D),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 9,
                  left: 18,
                  child: _circleControl(Icons.arrow_back_rounded,
                      () => Navigator.maybePop(context)),
                ),
              ]),
            ),
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(color: _pink),
              ),
            ),
          ]),
        ),
      );

  Widget _errorScaffold(Object? error) => Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          foregroundColor: Colors.white,
          title: Text(widget.anime?.title ?? 'Detail Anime'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded, color: _muted, size: 42),
              const SizedBox(height: 14),
              const Text('Detail gagal dimuat.',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _reload,
                style: FilledButton.styleFrom(backgroundColor: _pink),
                child: const Text('Coba lagi'),
              ),
            ]),
          ),
        ),
      );

  Widget _detailScaffold(AnimeDetail detail) {
    final episodes = detail.episodes;
    final visible = episodes.take(_visibleEpisodes).toList(growable: false);
    return Scaffold(
      backgroundColor: _bg,
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _hero(detail)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 19, 22, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.anime.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.45)),
                if (detail.japaneseTitle != null &&
                    detail.japaneseTitle != detail.anime.title) ...[
                  const SizedBox(height: 5),
                  Text(detail.japaneseTitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 12)),
                ],
                const SizedBox(height: 13),
                _metadata(detail),
                if (detail.anime.genres.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _genres(detail.anime.genres),
                ],
                const SizedBox(height: 20),
                _actions(detail),
                if (detail.synopsis != null) ...[
                  const SizedBox(height: 24),
                  const Text('Sinopsis',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(detail.synopsis!,
                      style: const TextStyle(
                          color: _muted, fontSize: 13, height: 1.55)),
                ],
                if (detail.studios.isNotEmpty ||
                    detail.producers.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _infoPanel(detail),
                ],
                const SizedBox(height: 26),
                _tabs(),
                const SizedBox(height: 12),
                if (_tab == 0) ...[
                  if (episodes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Text('Belum ada episode yang tersedia.',
                          style: TextStyle(color: _muted, fontSize: 13)),
                    )
                  else ...[
                    ...visible.map((episode) => _episodeTile(detail, episode)),
                    if (episodes.length > visible.length)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () => setState(() {
                              _visibleEpisodes = (_visibleEpisodes + 30)
                                  .clamp(0, episodes.length);
                            }),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _pink,
                              side: const BorderSide(color: Color(0x55F078A5)),
                            ),
                            child: Text(
                                'Muat lebih banyak (${episodes.length - visible.length} lagi)'),
                          ),
                        ),
                      ),
                  ],
                ] else
                  _commentsSection(detail),
                if (detail.seasons.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  const Text('Season & Spesial',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  _seasonList(detail.seasons),
                ],
                if (detail.recommended.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  const Text('Rekomendasi',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  _recommended(detail.recommended),
                ],
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _hero(AnimeDetail detail) => SizedBox(
        height: 300,
        child: Stack(children: [
          Positioned.fill(
            child: detail.anime.poster == null
                ? const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFE47A9E),
                          Color(0xFF985294),
                          Color(0xFF32366D),
                        ],
                      ),
                    ),
                  )
                : KitsuneImage(
                    url: detail.anime.poster,
                    fallback: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFE47A9E),
                            Color(0xFF985294),
                            Color(0xFF32366D),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x88000000),
                    Color(0x22000000),
                    Color(0xFF100D16),
                  ],
                  stops: [0, .55, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _circleControl(Icons.arrow_back_rounded,
                      () => Navigator.maybePop(context)),
                  _circleControl(
                      _saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      () => _toggleFavorite(detail)),
                ],
              ),
            ),
          ),
          if (detail.anime.score != null)
            Positioned(
              left: 22,
              bottom: 18,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xCC1A1422),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.star_rounded, color: _pink, size: 15),
                  const SizedBox(width: 4),
                  Text(detail.anime.score!,
                      style: const TextStyle(
                          color: _pink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
        ]),
      );

  Widget _circleControl(IconData icon, VoidCallback onTap) => Material(
        color: const Color(0x990F0D16),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, color: Colors.white, size: 21),
          ),
        ),
      );

  Widget _metadata(AnimeDetail detail) {
    final parts = <String>[
      if (_year(detail.anime.releaseDate) != null)
        _year(detail.anime.releaseDate)!,
      if (detail.anime.type != null) detail.anime.type!,
      if (detail.totalEpisodes > 0) '${detail.totalEpisodes} Eps',
      if (detail.duration != null) detail.duration!,
      if (detail.anime.status != null) detail.anime.status!,
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join('  •  '),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: _muted, fontSize: 11),
    );
  }

  static String? _year(String? value) {
    if (value == null) return null;
    final match = RegExp(r'(19|20)\d{2}').firstMatch(value);
    return match?.group(0);
  }

  Widget _genres(List<String> genres) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: genres
            .map((genre) => Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _panel,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(genre,
                      style: const TextStyle(
                          color: Color(0xFFD5CDDA), fontSize: 11)),
                ))
            .toList(),
      );

  void _openPlayer(AnimeDetail detail, AnimeEpisode episode) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PlayerScreen(detail: detail, episode: episode, api: _api),
      ),
    );
  }

  Widget _actions(AnimeDetail detail) {
    final firstEpisode = detail.episodes.isEmpty ? null : detail.episodes.first;
    return Row(children: [
      Expanded(
        child: SizedBox(
          height: 49,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                  colors: [Color(0xFFED689F), Color(0xFF8752B6)]),
            ),
            child: ElevatedButton.icon(
              onPressed: firstEpisode == null
                  ? null
                  : () => _openPlayer(detail, firstEpisode),
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: Text(firstEpisode == null
                  ? 'Belum ada episode'
                  : 'Tonton Eps ${firstEpisode.episodeNumber}'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.transparent,
                disabledForegroundColor: Colors.white54,
                shadowColor: Colors.transparent,
                shape: const StadiumBorder(),
                textStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 10),
      _roundAction(Icons.download_rounded, () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File unduhan belum tersedia untuk anime ini.'),
          ),
        );
      }),
      const SizedBox(width: 9),
      _roundAction(
        _liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        () {
          setState(() => _liked = !_liked);
          _prefs?.toggleLike(detail.anime.id);
        },
        color: _liked ? _pink : Colors.white,
      ),
    ]);
  }

  Widget _roundAction(IconData icon, VoidCallback onTap,
          {Color color = Colors.white}) =>
      Material(
        color: _panel,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      );

  Widget _infoPanel(AnimeDetail detail) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(children: [
          if (detail.studios.isNotEmpty)
            _infoRow('Studio', detail.studios.join(', ')),
          if (detail.producers.isNotEmpty)
            _infoRow('Producer', detail.producers.take(4).join(', ')),
          if (detail.aired != null) _infoRow('Tayang', detail.aired!),
          if (detail.premiered != null) _infoRow('Musim', detail.premiered!),
        ]),
      );

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 72,
            child: Text(label,
                style: const TextStyle(color: _muted, fontSize: 11)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(color: Colors.white, fontSize: 11)),
          ),
        ]),
      );

  Widget _tabs() => Row(children: [
        _tabButton('Episode', 0),
        const SizedBox(width: 25),
        _tabButton(
          _comments.isEmpty ? 'Komentar' : 'Komentar (${_comments.length})',
          1,
        ),
      ]);

  Widget _tabButton(String label, int index) => InkWell(
        onTap: () => setState(() => _tab = index),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(label,
                style: TextStyle(
                    color: _tab == index ? Colors.white : _muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            Container(
              height: 2.5,
              width: 34,
              decoration: BoxDecoration(
                  color: _tab == index ? _pink : Colors.transparent,
                  borderRadius: BorderRadius.circular(4)),
            ),
          ]),
        ),
      );

  Widget _episodeTile(AnimeDetail detail, AnimeEpisode episode) => InkWell(
        onTap: () => _openPlayer(detail, episode),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Container(
                width: 92,
                height: 62,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFE76A9B),
                        Color(0xFF75439B),
                        Color(0xFF3B376C),
                      ]),
                ),
                child: Stack(children: [
                  Center(
                    child: Text('${episode.episodeNumber}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                  ),
                  const Positioned(
                    right: 7,
                    bottom: 6,
                    child: Icon(Icons.play_circle_outline_rounded,
                        color: Colors.white70, size: 19),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(episode.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    if (episode.hasSub) _badge('Sub', const Color(0xFF57D5BC)),
                    if (episode.hasDub) _badge('Dub', const Color(0xFF9BB6FF)),
                    if (episode.filler)
                      _badge('Filler', const Color(0xFFFFC977)),
                    Text('Episode ${episode.episodeNumber}',
                        style: const TextStyle(color: _muted, fontSize: 10)),
                  ]),
                ],
              ),
            ),
            const Icon(Icons.play_circle_outline_rounded,
                color: _muted, size: 22),
          ]),
        ),
      );

  Widget _badge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 9, fontWeight: FontWeight.w700)),
      );

  Widget _commentsSection(AnimeDetail detail) {
    final currentUserId = _auth?.currentUser?.id ?? 'demo-user';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: .07)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('comment-input'),
                  controller: _commentController,
                  enabled: !_commentSubmitting,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 500,
                  textAlignVertical: TextAlignVertical.center,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Tulis komentar tentang anime ini...',
                    hintStyle: TextStyle(color: _muted, fontSize: 13),
                    border: InputBorder.none,
                    counterText: '',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _pink.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: IconButton(
                  key: const ValueKey('comment-submit'),
                  tooltip: 'Kirim komentar',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 36, height: 36),
                  onPressed:
                      _commentSubmitting ? null : () => _submitComment(detail),
                  icon: _commentSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _pink,
                          ),
                        )
                      : const Icon(Icons.send_rounded, color: _pink, size: 18),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_commentsLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator(color: _pink)),
          )
        else if (_commentsError != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: .06)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, color: _muted, size: 22),
                const SizedBox(height: 8),
                Text(
                  _commentsError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _muted, fontSize: 12, height: 1.45),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _loadComments,
                  style: TextButton.styleFrom(
                    foregroundColor: _pink,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Coba lagi',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          )
        else if (_comments.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: .06)),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chat_bubble_outline_rounded,
                    color: _muted, size: 22),
                SizedBox(height: 8),
                Text(
                  'Belum ada komentar. Jadilah yang pertama!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < _comments.length; i++) ...[
            _commentCard(
              _comments[i],
              canDelete: _comments[i].userId == currentUserId,
            ),
            if (i < _comments.length - 1) const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _commentCard(AnimeComment comment, {required bool canDelete}) {
    final initial = comment.username.isEmpty
        ? '?'
        : comment.username.characters.first.toUpperCase();
    return Container(
      key: ValueKey('comment-${comment.id}'),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFFF17AA8), Color(0xFF8B63C2)],
              ),
            ),
            child: Text(initial,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(comment.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ),
                  Text(_relativeTime(comment.createdAt),
                      style: const TextStyle(color: _muted, fontSize: 10)),
                ]),
                const SizedBox(height: 5),
                Text(comment.body,
                    style: const TextStyle(
                        color: Color(0xFFE3DCEB), fontSize: 12, height: 1.45)),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              key: ValueKey('delete-comment-${comment.id}'),
              tooltip: 'Hapus komentar',
              onPressed: () => _deleteComment(comment),
              icon: const Icon(Icons.delete_outline_rounded,
                  color: _muted, size: 18),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  static String _relativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inHours < 1) return '${diff.inMinutes} mnt lalu';
    if (diff.inDays < 1) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${time.day}/${time.month}/${time.year}';
  }

  Widget _seasonList(List<AnimeSeason> seasons) => SizedBox(
        height: 126,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: seasons.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final season = seasons[index];
            return SizedBox(
              width: 84,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DetailScreen(
                      anime: AnimeItem(id: season.id, title: season.title),
                      api: _api,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 84,
                          child: season.poster == null
                              ? const ColoredBox(
                                  color: _panel,
                                  child:
                                      Icon(Icons.movie_outlined, color: _muted),
                                )
                              : KitsuneImage(
                                  url: season.poster,
                                  fallback: const ColoredBox(
                                    color: _panel,
                                    child: Icon(Icons.movie_outlined,
                                        color: _muted),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(season.season ?? season.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            );
          },
        ),
      );

  Widget _recommended(List<AnimeItem> items) => SizedBox(
        height: 190,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 11),
          itemBuilder: (context, index) {
            final anime = items[index];
            return SizedBox(
              width: 104,
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DetailScreen(anime: anime, api: _api),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: SizedBox(
                          width: 104,
                          child: anime.poster == null
                              ? const ColoredBox(
                                  color: _panel,
                                  child:
                                      Icon(Icons.movie_outlined, color: _muted),
                                )
                              : KitsuneImage(
                                  url: anime.poster,
                                  fallback: const ColoredBox(
                                    color: _panel,
                                    child: Icon(Icons.broken_image_outlined,
                                        color: _muted),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(anime.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            );
          },
        ),
      );
}
