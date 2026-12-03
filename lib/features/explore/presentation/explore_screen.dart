import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/kitsune_image.dart';
import '../../detail/presentation/detail_screen.dart';
import '../data/anizen_api.dart';

const _background = Color(0xFF0C0A12);
const _surface = Color(0xFF1A1525);
const _secondary = Color(0xFFA59AAF);
const _accent = Color(0xFFF178A7);

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.onBack, this.api});

  final VoidCallback? onBack;
  final AnizenApi? api;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  late final bool _ownsApi = widget.api == null;
  late final AnizenApi _api = widget.api ?? AnizenApi();
  Timer? _debounce;
  int _requestId = 0;
  int _categoryIndex = 0;
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  List<AnimeItem> _items = const [];
  String? _filterType;
  String? _filterStatus;

  bool get _hasActiveFilter => _filterType != null || _filterStatus != null;

  static const _categoryPaths = [
    'top-airing',
    'genre/action',
    'genre/romance',
    'genre/isekai',
    'genre/slice-of-life',
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _page = 1;
      _hasMore = true;
    });
    try {
      final items = await _fetchPage(1);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _items = items;
        _loading = false;
        _hasMore = items.length >= 20;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _error = 'Tidak dapat memuat anime. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  Future<List<AnimeItem>> _fetchPage(int page) {
    final query = _searchController.text.trim();
    if (_hasActiveFilter) {
      return _api.filter(
        keyword: query.isEmpty ? null : query,
        type: _filterType,
        status: _filterStatus,
        page: page,
      );
    }
    return query.isNotEmpty
        ? _api.search(query, page: page)
        : _api.category(_categoryPaths[_categoryIndex], page: page);
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore || _error != null) return;
    final requestId = _requestId;
    setState(() => _loadingMore = true);
    try {
      final items = await _fetchPage(_page + 1);
      if (!mounted || requestId != _requestId) return;
      final existing = _items.map((item) => item.id).toSet();
      final fresh = items
          .where((item) => !existing.contains(item.id))
          .toList(growable: false);
      setState(() {
        _page += 1;
        _items = [..._items, ...fresh];
        _loadingMore = false;
        _hasMore = items.length >= 20;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _loadingMore = false);
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _load);
  }

  static const _categories = [
    'Semua',
    'Action',
    'Romance',
    'Isekai',
    'Slice of Life'
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    if (_ownsApi) _api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              sliver: SliverList(
                  delegate: SliverChildListDelegate([
                Row(children: [
                  IconButton(
                    key: const ValueKey('explore-back'),
                    tooltip: 'Kembali',
                    onPressed: () {
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else {
                        Navigator.maybePop(context);
                      }
                    },
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                  ),
                  const SizedBox(width: 4),
                  const Text('Jelajah',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.6)),
                ]),
                const SizedBox(height: 20),
                _searchField(),
                const SizedBox(height: 17),
                _categoryList(),
                const SizedBox(height: 26),
                _sectionHeader(_searchController.text.trim().isEmpty
                    ? 'Teratas Minggu Ini'
                    : 'Hasil Pencarian'),
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(
                        child: CircularProgressIndicator(color: _accent)),
                  )
                else if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 38),
                    child: Column(children: [
                      Text(_error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _secondary)),
                      const SizedBox(height: 12),
                      TextButton(
                          onPressed: _load, child: const Text('Coba lagi')),
                    ]),
                  )
                else if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 44),
                    child: Center(
                        child: Text('Anime tidak ditemukan',
                            style: TextStyle(color: _secondary))),
                  )
                else
                  _animeGrid(_items),
                if (_loadingMore)
                  const Padding(
                    padding: EdgeInsets.only(top: 20),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: _accent, strokeWidth: 2.4),
                      ),
                    ),
                  ),
              ])),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchField() => Container(
        height: 52,
        decoration: BoxDecoration(
            color: _surface, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const SizedBox(width: 15),
          const Icon(Icons.search_rounded, size: 21, color: _secondary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Cari judul anime...',
                hintStyle: TextStyle(color: _secondary, fontSize: 13),
                border: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              tooltip: 'Hapus pencarian',
              onPressed: () {
                _searchController.clear();
                setState(() {});
                _load();
              },
              icon: const Icon(Icons.close_rounded, size: 20, color: _accent),
            ),
          IconButton(
            key: const ValueKey('explore-filter-button'),
            tooltip: 'Filter anime',
            onPressed: _openFilterSheet,
            icon: Icon(
              Icons.tune_rounded,
              size: 20,
              color: _hasActiveFilter ? _accent : _secondary,
            ),
          ),
          const SizedBox(width: 5),
        ]),
      );

  Widget _categoryList() => SizedBox(
        height: 39,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 9),
          itemBuilder: (context, index) {
            final selected = index == _categoryIndex;
            return Material(
              color: selected ? Colors.transparent : _surface,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  setState(() => _categoryIndex = index);
                  if (_searchController.text.trim().isEmpty) _load();
                },
                child: Ink(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: selected
                        ? const LinearGradient(
                            colors: [Color(0xFFE964A0), Color(0xFF8E53B3)])
                        : null,
                    color: selected ? null : _surface,
                  ),
                  child: Text(_categories[index],
                      style: TextStyle(
                        color:
                            selected ? Colors.white : const Color(0xFFD1C9D8),
                        fontSize: 12,
                        height: 1.1,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      )),
                ),
              ),
            );
          },
        ),
      );

  Widget _sectionHeader(String title) => Row(children: [
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3))),
        TextButton(
          key: const ValueKey('explore-see-all'),
          onPressed: _resetFiltersAndLoad,
          style: TextButton.styleFrom(
              foregroundColor: _accent,
              padding: EdgeInsets.zero,
              minimumSize: Size.zero),
          child: Text(_hasActiveFilter ? 'Reset filter' : 'Lihat semua',
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ]);

  void _resetFiltersAndLoad() {
    _searchController.clear();
    setState(() {
      _categoryIndex = 0;
      _filterType = null;
      _filterStatus = null;
    });
    _load();
  }

  Future<void> _openFilterSheet() async {
    var draftType = _filterType;
    var draftStatus = _filterStatus;
    final applied = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Filter Anime',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                const Text('Tipe',
                    style: TextStyle(
                        color: _secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final option in const [
                    (null, 'Semua'),
                    ('tv', 'TV'),
                    ('movie', 'Movie'),
                    ('ova', 'OVA'),
                    ('ona', 'ONA'),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      selected: draftType == option.$1,
                      selectedColor: _accent,
                      backgroundColor: _background,
                      labelStyle: TextStyle(
                        color: draftType == option.$1
                            ? Colors.white
                            : const Color(0xFFD1C9D8),
                        fontSize: 12,
                      ),
                      onSelected: (_) =>
                          setModalState(() => draftType = option.$1),
                    ),
                ]),
                const SizedBox(height: 16),
                const Text('Status',
                    style: TextStyle(
                        color: _secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final option in const [
                    (null, 'Semua'),
                    ('currently-airing', 'Tayang'),
                    ('finished-airing', 'Selesai'),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      selected: draftStatus == option.$1,
                      selectedColor: _accent,
                      backgroundColor: _background,
                      labelStyle: TextStyle(
                        color: draftStatus == option.$1
                            ? Colors.white
                            : const Color(0xFFD1C9D8),
                        fontSize: 12,
                      ),
                      onSelected: (_) =>
                          setModalState(() => draftStatus = option.$1),
                    ),
                ]),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        draftType = null;
                        draftStatus = null;
                        Navigator.pop(context, true);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _secondary,
                        side: const BorderSide(color: Color(0xFF393044)),
                      ),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Terapkan'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        _filterType = draftType;
        _filterStatus = draftStatus;
      });
      _load();
    }
  }

  Widget _animeGrid(List<AnimeItem> items) => GridView.builder(
        key: const ValueKey('anizen-results'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 11,
          mainAxisSpacing: 18,
          childAspectRatio: .57,
        ),
        itemBuilder: (context, index) => _animeTile(items[index]),
      );

  Widget _animeTile(AnimeItem anime) => InkWell(
        key: ValueKey('anime-${anime.id}'),
        borderRadius: BorderRadius.circular(15),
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
                borderRadius: BorderRadius.circular(15),
                child: SizedBox(
                  width: double.infinity,
                  child: anime.poster == null
                      ? const ColoredBox(
                          color: _surface,
                          child: Icon(Icons.movie_outlined, color: _secondary),
                        )
                      : KitsuneImage(
                          url: anime.poster,
                          fallback: const ColoredBox(
                            color: _surface,
                            child: Icon(Icons.broken_image_outlined,
                                color: _secondary),
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(anime.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
                [
                  anime.type,
                  if (anime.subCount != null) 'Sub ${anime.subCount}'
                ].whereType<String>().join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _secondary, fontSize: 10)),
          ],
        ),
      );
}
