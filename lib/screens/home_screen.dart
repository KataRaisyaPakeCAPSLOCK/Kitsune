import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            // Logo Icon AnimeNusantara
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.mutedBlue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.play_arrow_rounded, color: AppColors.offWhite, size: 20),
            ),
            const SizedBox(width: 10),
            Text.rich(
              TextSpan(
                text: 'Anime',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.offWhite : AppColors.deepDark,
                ),
                children: const [
                  TextSpan(
                    text: 'Nusantara',
                    style: TextStyle(color: AppColors.mutedBlue),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () {
              // Notifikasi episode baru dari Supabase Realtime broadcast
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          // ===================================================================
          // INTEGRASI FASTAPI:
          // Panggil ApiService.getTrendingAnime() untuk memperbarui daftar anime
          // ===================================================================
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              // ===============================================================
              // 1. CAROUSEL / HERO BANNER: ANIME TRENDING MINGGU INI
              // ===============================================================
              _buildSectionTitle(context, 'Sedang Trending di Nusantara'),
              _buildTrendingCarousel(context),

              const SizedBox(height: 20),

              // ===============================================================
              // 2. INDIKATOR RESUME / LANJUTKAN TONTONAN (F04 Watchlist & History)
              // ===============================================================
              _buildResumeWatchingBar(context),

              const SizedBox(height: 20),

              // ===============================================================
              // 3. HORIZONTAL SCROLL LIST: RILIS TERBARU
              // ===============================================================
              _buildSectionTitle(context, 'Rilis Terbaru Musim Ini'),
              _buildLatestReleaseList(context),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Text(
            'Lihat Semua',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.mutedBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendingCarousel(BuildContext context) {
    // =========================================================================
    // INTEGRASI FASTAPI:
    // FutureBuilder / BlocBuilder menghubungkan endpoint /api/v1/anime/trending
    // =========================================================================
    return SizedBox(
      height: 200,
      child: PageView(
        controller: PageController(viewportFraction: 0.9),
        children: [
          _buildHeroCard(
            context,
            title: 'Garuda: Guardian of the Heavens',
            genre: 'Action · Fantasy · Mitologi',
            rating: '8.94',
            episodes: 'Episode 4 Baru',
            imageAsset: 'assets/images/anime_garuda.jpg',
          ),
          _buildHeroCard(
            context,
            title: 'Phantom Vigilante: Jakarta Nights',
            genre: 'Cyberpunk · Action · Misteri',
            rating: '8.82',
            episodes: 'Episode 3 Baru',
            imageAsset: 'assets/images/anime_cyber.jpg',
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(
      BuildContext context, {
        required String title,
        required String genre,
        required String rating,
        required String episodes,
        required String imageAsset,
      }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.darkCharcoal,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x2A000000), blurRadius: 10, offset: Offset(0, 4))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Gradient Scrim Background (Anti-broken image fallback container)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1B263B), Color(0xFF0D1B2A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          // Scrim overlay hitam
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, Color(0xCC131515), Color(0xF5131515)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          // Content info & CTA
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                    const SizedBox(width: 4),
                    Text(rating, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13)),
                    const SizedBox(width: 10),
                    Text(genre, style: const TextStyle(color: AppColors.sageGreen, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: const TextStyle(color: AppColors.offWhite, fontSize: 18, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        // Navigasi ke Halaman Nonton (Player)
                        Navigator.pushNamed(context, '/player');
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: const Text('Tonton Sekarang'),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: () {
                        // Navigasi ke Detail Anime
                        Navigator.pushNamed(context, '/detail');
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.offWhite,
                        side: const BorderSide(color: AppColors.sageGreen),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      child: const Text('Detail'),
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

  Widget _buildResumeWatchingBar(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.darkCharcoal,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.sageGreen.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.mutedBlue.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.movie_outlined, color: AppColors.mutedBlue),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lanjutkan Menonton (F04)',
                  style: TextStyle(color: AppColors.sageGreen, fontSize: 11, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Garuda: Episode 2 (14:00 / 23:45)',
                  style: TextStyle(color: AppColors.offWhite, fontSize: 13, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: 14 / 23.75,
                  backgroundColor: AppColors.deepDark,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.mutedBlue),
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.play_circle_fill, color: AppColors.mutedBlue, size: 34),
            onPressed: () => Navigator.pushNamed(context, '/player'),
          ),
        ],
      ),
    );
  }

  Widget _buildLatestReleaseList(BuildContext context) {
    return SizedBox(
      height: 220,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          _buildPosterCard(context, 'The Tale of Tropical Stars', 'Ep 13 · Selesai', '9.15'),
          _buildPosterCard(context, 'Nusantara: Sky Islands', 'Ep 2 · Baru', '8.76'),
          _buildPosterCard(context, 'Cyber Wayang 2099', 'Ep 16 · Lengkap', '8.65'),
          _buildPosterCard(context, 'Maritime Odyssey', 'Ep 26 · Sub Indo', '8.89'),
        ],
      ),
    );
  }

  Widget _buildPosterCard(BuildContext context, String title, String ep, String score) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/detail'),
      child: Container(
        width: 130,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 160,
              decoration: BoxDecoration(
                color: AppColors.darkCharcoal,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.sageGreen.withValues(alpha: 0.2)),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.deepDark.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text('★ $score', style: const TextStyle(fontSize: 10, color: Colors.amber, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
            Text(
              ep,
              style: const TextStyle(fontSize: 11, color: AppColors.sageGreen),
            ),
          ],
        ),
      ),
    );
  }
}
